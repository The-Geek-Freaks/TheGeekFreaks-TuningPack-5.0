#include <windows.h>
#include <d3d11.h>
#include <d3dcompiler.h>
#include <dxgi.h>
#include <algorithm>
#include <cstdio>
#include <cstring>
#include <vector>
#include <string>
#define CHECK(x) do { HRESULT h=(x); if(FAILED(h)){std::fprintf(stderr,"%s failed 0x%08lx\n",#x,(unsigned long)h);return 1;} } while(0)
static bool ready(ID3D11DeviceContext* c,ID3D11Query* q,void* out,UINT size){ULONGLONG until=GetTickCount64()+3000; HRESULT h; while((h=c->GetData(q,out,size,0))==S_FALSE){if(GetTickCount64()>until)return false;Sleep(1);} return h==S_OK;}
static std::string base64(const std::vector<unsigned char>& b){
 static const char* t="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";std::string r;r.reserve((b.size()+2)/3*4);
 for(size_t i=0;i<b.size();i+=3){unsigned x=(unsigned)b[i]<<16;if(i+1<b.size())x|=(unsigned)b[i+1]<<8;if(i+2<b.size())x|=b[i+2];r+=t[(x>>18)&63];r+=t[(x>>12)&63];r+=(i+1<b.size()?t[(x>>6)&63]:'=');r+=(i+2<b.size()?t[x&63]:'=');}return r;
}
int main(int argc,char** argv){
 bool warp=false;if(argc==2 && std::strcmp(argv[1],"--warp-check")==0)warp=true;else if(argc!=1){std::fputs("Usage: TGF5.RenderBench.exe [--warp-check]\n",stderr);return 2;}
 IDXGIFactory1* f=nullptr;CHECK(CreateDXGIFactory1(__uuidof(IDXGIFactory1),(void**)&f)); IDXGIAdapter1 *a=nullptr,*it=nullptr; DXGI_ADAPTER_DESC1 desc={}; SIZE_T mem=0;
 if(!warp)for(UINT i=0;;++i){HRESULT status=f->EnumAdapters1(i,&it);if(status==DXGI_ERROR_NOT_FOUND)break;if(FAILED(status)){std::fputs("Adapter enumeration failed\n",stderr);return 1;}DXGI_ADAPTER_DESC1 d={}; if(SUCCEEDED(it->GetDesc1(&d)) && !(d.Flags&DXGI_ADAPTER_FLAG_SOFTWARE) && d.VendorId!=0x1414 && (!a || d.DedicatedVideoMemory>mem)){if(a)a->Release();a=it;it=nullptr;desc=d;mem=d.DedicatedVideoMemory;} if(it)it->Release();it=nullptr;} if(!warp&&!a){std::fputs("No hardware adapter\n",stderr);return 1;}
 ID3D11Device* d=nullptr;ID3D11DeviceContext* c=nullptr;D3D_FEATURE_LEVEL level; D3D_FEATURE_LEVEL levels[]={D3D_FEATURE_LEVEL_11_0}; CHECK(D3D11CreateDevice(warp?nullptr:a,warp?D3D_DRIVER_TYPE_WARP:D3D_DRIVER_TYPE_UNKNOWN,nullptr,0,levels,1,D3D11_SDK_VERSION,&d,&level,&c));
 const char* vs=R"(
 cbuffer Animation:register(b0){float phase; float3 pad;};
 struct O {float4 pos:SV_POSITION; float3 n:NORMAL; float3 col:COLOR;};
 static const float3 P[8]={float3(-1,-1,-1),float3(1,-1,-1),float3(1,1,-1),float3(-1,1,-1),float3(-1,-1,1),float3(1,-1,1),float3(1,1,1),float3(-1,1,1)};
 static const uint I[36]={0,2,1,0,3,2,4,5,6,4,6,7,0,1,5,0,5,4,3,7,6,3,6,2,0,4,7,0,7,3,1,2,6,1,6,5};
 O main(uint v:SV_VertexID,uint id:SV_InstanceID){ O o; float3 p=P[I[v]]*.13; float angle=.45+(id%7)*.09+phase; float s=sin(angle), co=cos(angle); p=float3(p.x*co+p.z*s,p.y,-p.x*s+p.z*co); float gx=(int)(id%20)-9.5, gy=(int)((id/20)%12)-5.5, gz=(id/240)*.55; p+=float3(gx*.34,gy*.34,4.2+gz); o.pos=float4(p.x*1.1,p.y*1.95,p.z-.1,p.z); o.n=normalize(P[I[v]]); o.col=float3(.35+(id%5)*.1,.35+(id%3)*.12,.7); return o; }
 )";
 const char* ps=R"(float4 main(float4 pos:SV_POSITION,float3 n:NORMAL,float3 col:COLOR):SV_TARGET { float light=.25+.75*saturate(dot(normalize(n),normalize(float3(.4,.8,-.5)))); return float4(col*light,1); })";
 ID3DBlob *vb=nullptr,*pb=nullptr,*errors=nullptr;CHECK(D3DCompile(vs,strlen(vs),nullptr,nullptr,nullptr,"main","vs_5_0",D3DCOMPILE_OPTIMIZATION_LEVEL3,0,&vb,&errors));CHECK(D3DCompile(ps,strlen(ps),nullptr,nullptr,nullptr,"main","ps_5_0",D3DCOMPILE_OPTIMIZATION_LEVEL3,0,&pb,&errors));
 ID3D11VertexShader* vert=nullptr;ID3D11PixelShader* pixel=nullptr;CHECK(d->CreateVertexShader(vb->GetBufferPointer(),vb->GetBufferSize(),nullptr,&vert));CHECK(d->CreatePixelShader(pb->GetBufferPointer(),pb->GetBufferSize(),nullptr,&pixel));
 const UINT width=warp?640:1920,height=warp?360:1080; D3D11_TEXTURE2D_DESC td={};td.Width=width;td.Height=height;td.MipLevels=td.ArraySize=1;td.Format=DXGI_FORMAT_R8G8B8A8_UNORM;td.SampleDesc.Count=1;td.Usage=D3D11_USAGE_DEFAULT;td.BindFlags=D3D11_BIND_RENDER_TARGET;
 ID3D11Texture2D *color=nullptr,*depth=nullptr,*staging=nullptr; CHECK(d->CreateTexture2D(&td,nullptr,&color));ID3D11RenderTargetView* rtv=nullptr;CHECK(d->CreateRenderTargetView(color,nullptr,&rtv));
 td.Format=DXGI_FORMAT_D24_UNORM_S8_UINT;td.BindFlags=D3D11_BIND_DEPTH_STENCIL;CHECK(d->CreateTexture2D(&td,nullptr,&depth));ID3D11DepthStencilView* dsv=nullptr;CHECK(d->CreateDepthStencilView(depth,nullptr,&dsv));td.Format=DXGI_FORMAT_R8G8B8A8_UNORM;td.Usage=D3D11_USAGE_STAGING;td.BindFlags=0;td.CPUAccessFlags=D3D11_CPU_ACCESS_READ;CHECK(d->CreateTexture2D(&td,nullptr,&staging));
 D3D11_BUFFER_DESC cbdesc={};cbdesc.ByteWidth=16;cbdesc.Usage=D3D11_USAGE_DEFAULT;cbdesc.BindFlags=D3D11_BIND_CONSTANT_BUFFER;ID3D11Buffer* cb=nullptr;CHECK(d->CreateBuffer(&cbdesc,nullptr,&cb));c->VSSetConstantBuffers(0,1,&cb);
 ID3D11Query *dis=nullptr,*start=nullptr,*end=nullptr;if(!warp){D3D11_QUERY_DESC q={D3D11_QUERY_TIMESTAMP_DISJOINT,0};CHECK(d->CreateQuery(&q,&dis));q.Query=D3D11_QUERY_TIMESTAMP;CHECK(d->CreateQuery(&q,&start));CHECK(d->CreateQuery(&q,&end));}
 D3D11_VIEWPORT viewport={0,0,(FLOAT)width,(FLOAT)height,0,1};c->RSSetViewports(1,&viewport);c->OMSetRenderTargets(1,&rtv,dsv);c->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);c->VSSetShader(vert,nullptr,0);c->PSSetShader(pixel,nullptr,0); const float clear[]={0,0,0,1};std::vector<double> times;
 if(warp){float phase[4]={0,0,0,0};c->UpdateSubresource(cb,0,nullptr,phase,0,0);c->ClearRenderTargetView(rtv,clear);c->ClearDepthStencilView(dsv,D3D11_CLEAR_DEPTH|D3D11_CLEAR_STENCIL,1,0);c->DrawInstanced(36,480,0,0);c->Flush();}
 if(!warp)for(int sample=0;sample<8;++sample){
  c->Begin(dis);c->End(start);
  for(int frame=0;frame<16;++frame){float phase[4]={(sample*16+frame)*.025f,0,0,0};c->UpdateSubresource(cb,0,nullptr,phase,0,0);c->ClearRenderTargetView(rtv,clear);c->ClearDepthStencilView(dsv,D3D11_CLEAR_DEPTH|D3D11_CLEAR_STENCIL,1,0);c->DrawInstanced(36,480,0,0);}
  c->End(end);c->End(dis);c->Flush();D3D11_QUERY_DATA_TIMESTAMP_DISJOINT info={};UINT64 t0=0,t1=0;
  if(!ready(c,dis,&info,sizeof(info))||!ready(c,start,&t0,sizeof(t0))||!ready(c,end,&t1,sizeof(t1))||info.Disjoint||!info.Frequency||t1<=t0){std::fputs("GPU timer unavailable\n",stderr);return 1;}
  if(sample)times.push_back(1000.0*(double)(t1-t0)/(double)info.Frequency/16.0);
 }
 c->CopyResource(staging,color);D3D11_MAPPED_SUBRESOURCE mapped={};CHECK(c->Map(staging,0,D3D11_MAP_READ,0,&mapped));unsigned colored=0;std::vector<unsigned char> image(320*180*4);
 for(UINT y=0;y<height;++y){auto p=(const unsigned char*)mapped.pData+y*mapped.RowPitch;for(UINT x=0;x<width;++x){if(p[x*4]||p[x*4+1]||p[x*4+2])++colored;UINT step=warp?2:6;if(y%step==0&&x%step==0){size_t i=((y/step)*320+x/step)*4;image[i]=p[x*4+2];image[i+1]=p[x*4+1];image[i+2]=p[x*4];image[i+3]=255;}}}
 c->Unmap(staging,0);if(colored<(warp?100u:1000u)){std::fputs("Rendered output empty\n",stderr);return 1;}if(warp){std::string frame=base64(image);std::printf("{\"Mode\":\"warp-check\",\"Device\":\"Microsoft WARP\",\"Width\":%u,\"Height\":%u,\"ColoredPixels\":%u,\"FrameWidth\":320,\"FrameHeight\":180,\"FrameBase64\":\"%s\"}\n",width,height,colored,frame.c_str());return 0;}std::sort(times.begin(),times.end());double ms=times[times.size()/2];std::string frame=base64(image); char gpu[512]={};WideCharToMultiByte(CP_UTF8,0,desc.Description,-1,gpu,sizeof(gpu),nullptr,nullptr);for(char* p=gpu;*p;++p)if(*p=='"'||*p=='\\'||(unsigned char)*p<32)*p=' ';std::printf("{\"GPUName\":\"%s\",\"Milliseconds\":%.6f,\"FramesPerSecond\":%.3f,\"Width\":%u,\"Height\":%u,\"ColoredPixels\":%u,\"Samples\":%u,\"FramesPerBatch\":16,\"FrameWidth\":320,\"FrameHeight\":180,\"FrameBase64\":\"%s\"}\n",gpu,ms,1000.0/ms,width,height,colored,(unsigned)times.size(),frame.c_str());return 0;
}
