#include <windows.h>
#include <d3d11.h>
#include <d3dcompiler.h>
#include <dxgi.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <vector>

static int fail(const char* message, HRESULT hr) {
    std::fprintf(stderr, "%s (0x%08lx)\n", message, (unsigned long)hr);
    return 1;
}
#define CHECK(x) do { HRESULT result_ = (x); if (FAILED(result_)) return fail(#x, result_); } while (0)

static uint32_t step(uint32_t x) {
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    return x * 1664525u + 1013904223u;
}

static bool wait_query(ID3D11DeviceContext* ctx, ID3D11Query* query, void* data, UINT size) {
    const ULONGLONG deadline = GetTickCount64() + 5000;
    HRESULT status;
    while ((status = ctx->GetData(query, data, size, 0)) == S_FALSE) {
        if (GetTickCount64() >= deadline) return false;
        Sleep(1);
    }
    return status == S_OK;
}

int main() {
    IDXGIFactory1* factory = nullptr;
    CHECK(CreateDXGIFactory1(__uuidof(IDXGIFactory1), (void**)&factory));
    IDXGIAdapter1 *chosen = nullptr, *candidate = nullptr;
    SIZE_T max_memory = 0;
    DXGI_ADAPTER_DESC1 desc = {};
    for (UINT index = 0;; ++index) {
        HRESULT status = factory->EnumAdapters1(index, &candidate);
        if (status == DXGI_ERROR_NOT_FOUND) break;
        if (FAILED(status)) return fail("Adapter enumeration failed", status);
        DXGI_ADAPTER_DESC1 info = {};
        if (SUCCEEDED(candidate->GetDesc1(&info)) && !(info.Flags & DXGI_ADAPTER_FLAG_SOFTWARE) && info.VendorId != 0x1414 &&
            (!chosen || info.DedicatedVideoMemory > max_memory)) {
            if (chosen) chosen->Release();
            chosen = candidate;
            candidate = nullptr;
            desc = info;
            max_memory = info.DedicatedVideoMemory;
        }
        if (candidate) candidate->Release();
        candidate = nullptr;
    }
    if (!chosen) return fail("No Direct3D hardware adapter", E_FAIL);

    ID3D11Device* device = nullptr;
    ID3D11DeviceContext* ctx = nullptr;
    D3D_FEATURE_LEVEL level;
    const D3D_FEATURE_LEVEL levels[] = { D3D_FEATURE_LEVEL_11_0 };
    CHECK(D3D11CreateDevice(chosen, D3D_DRIVER_TYPE_UNKNOWN, nullptr, 0, levels, 1,
                            D3D11_SDK_VERSION, &device, &level, &ctx));
    const char* code =
        "RWStructuredBuffer<uint> data : register(u0);"
        "[numthreads(256,1,1)] void main(uint3 id : SV_DispatchThreadID) {"
        " uint x=data[id.x]; [loop] for(uint j=0;j<32;j++) {"
        " x^=x<<13; x^=x>>17; x^=x<<5; x=x*1664525u+1013904223u; } data[id.x]=x; }";
    ID3DBlob *blob = nullptr, *errors = nullptr;
    HRESULT status = D3DCompile(code, std::strlen(code), nullptr, nullptr, nullptr, "main", "cs_5_0",
                                D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &blob, &errors);
    if (FAILED(status)) {
        if (errors) std::fprintf(stderr, "%s\n", (char*)errors->GetBufferPointer());
        return fail("Compute shader compile failed", status);
    }
    ID3D11ComputeShader* shader = nullptr;
    CHECK(device->CreateComputeShader(blob->GetBufferPointer(), blob->GetBufferSize(), nullptr, &shader));
    const UINT elements = 65536, dispatches = 16, samples = 7, iterations = 32;
    std::vector<uint32_t> input(elements);
    for (UINT i = 0; i < elements; ++i) input[i] = i;
    D3D11_BUFFER_DESC bd = {};
    bd.ByteWidth = elements * 4;
    bd.Usage = D3D11_USAGE_DEFAULT;
    bd.BindFlags = D3D11_BIND_UNORDERED_ACCESS;
    bd.MiscFlags = D3D11_RESOURCE_MISC_BUFFER_STRUCTURED;
    bd.StructureByteStride = 4;
    D3D11_SUBRESOURCE_DATA init = {};
    init.pSysMem = input.data();
    ID3D11Buffer* buffer = nullptr;
    CHECK(device->CreateBuffer(&bd, &init, &buffer));
    ID3D11UnorderedAccessView* uav = nullptr;
    CHECK(device->CreateUnorderedAccessView(buffer, nullptr, &uav));
    D3D11_BUFFER_DESC staging = bd;
    staging.Usage = D3D11_USAGE_STAGING;
    staging.BindFlags = 0;
    staging.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    staging.MiscFlags = 0;
    staging.StructureByteStride = 0;
    ID3D11Buffer* readback = nullptr;
    CHECK(device->CreateBuffer(&staging, nullptr, &readback));
    D3D11_QUERY_DESC qd = {};
    ID3D11Query *disjoint = nullptr, *start = nullptr, *end = nullptr;
    qd.Query = D3D11_QUERY_TIMESTAMP_DISJOINT;
    CHECK(device->CreateQuery(&qd, &disjoint));
    qd.Query = D3D11_QUERY_TIMESTAMP;
    CHECK(device->CreateQuery(&qd, &start));
    CHECK(device->CreateQuery(&qd, &end));
    ctx->CSSetShader(shader, nullptr, 0);
    ctx->CSSetUnorderedAccessViews(0, 1, &uav, nullptr);
    // One warm-up batch, then seven independently timestamped GPU batches.
    for (UINT j = 0; j < dispatches; ++j) ctx->Dispatch(elements / 256, 1, 1);
    std::vector<double> durations;
    for (UINT sample = 0; sample < samples; ++sample) {
        ctx->Begin(disjoint);
        ctx->End(start);
        for (UINT j = 0; j < dispatches; ++j) ctx->Dispatch(elements / 256, 1, 1);
        ctx->End(end);
        ctx->End(disjoint);
        ctx->Flush();
        D3D11_QUERY_DATA_TIMESTAMP_DISJOINT timing = {};
        UINT64 a = 0, b = 0;
        if (!wait_query(ctx, disjoint, &timing, sizeof(timing)) ||
            !wait_query(ctx, start, &a, sizeof(a)) || !wait_query(ctx, end, &b, sizeof(b)))
            return fail("GPU timestamp query failed or timed out", E_FAIL);
        if (timing.Disjoint || !timing.Frequency || b <= a) return fail("GPU timestamp invalid", E_FAIL);
        durations.push_back(1000.0 * double(b - a) / double(timing.Frequency));
    }
    ID3D11UnorderedAccessView* none = nullptr;
    ctx->CSSetUnorderedAccessViews(0, 1, &none, nullptr);
    ctx->CopyResource(readback, buffer);
    D3D11_MAPPED_SUBRESOURCE mapped = {};
    CHECK(ctx->Map(readback, 0, D3D11_MAP_READ, 0, &mapped));
    auto* out = static_cast<uint32_t*>(mapped.pData);
    for (UINT i = 0; i < elements; i += 997) {
        uint32_t expected = i;
        for (UINT j = 0; j < (samples + 1) * dispatches * iterations; ++j) expected = step(expected);
        if (out[i] != expected) return fail("GPU readback verification failed", E_FAIL);
    }
    ctx->Unmap(readback, 0);
    std::sort(durations.begin(), durations.end());
    double milliseconds = durations[samples / 2];
    double throughput = double(elements) * dispatches * iterations / (milliseconds * 1000.0);
    if (!std::isfinite(throughput) || throughput <= 0) return fail("GPU throughput invalid", E_FAIL);
    char name[256] = {};
    WideCharToMultiByte(CP_UTF8, 0, desc.Description, -1, name, sizeof(name), nullptr, nullptr);
    for (char* p = name; *p; ++p) if (*p == '"' || *p == '\\' || (unsigned char)*p < 32) *p = ' ';
    std::printf("{\"adapter\":\"%s\",\"milliseconds\":%.6f,\"million_iterations_per_second\":%.3f,\"elements\":%u,\"dispatches\":%u,\"iterations\":%u,\"samples\":%u,\"warmup_batches\":1,\"verified\":true}\n",
                name, milliseconds, throughput, elements, dispatches, iterations, samples);
    ctx->ClearState();
    end->Release(); start->Release(); disjoint->Release(); readback->Release(); uav->Release();
    buffer->Release(); shader->Release(); blob->Release(); if (errors) errors->Release();
    ctx->Release(); device->Release(); chosen->Release(); factory->Release();
    return 0;
}
