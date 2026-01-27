# 🌐 TGF Tuning Pack 5.0 - REST API Documentation

## Overview

TGF5 uses a secure REST API for all cloud features including leaderboards, news, plugins, and updates.

**Base URL:** `https://tp5.tgfsense.work`

## Authentication

All API requests require HMAC-SHA256 authentication.

### Headers

| Header | Description |
|--------|-------------|
| `X-TGF-Timestamp` | Unix timestamp (seconds) |
| `X-TGF-HardwareId` | Unique hardware identifier |
| `X-TGF-Signature` | HMAC-SHA256 signature |
| `Content-Type` | `application/json` |

### Signature Generation

```powershell
$timestamp = [DateTimeOffset]::Now.ToUnixTimeSeconds()
$hardwareId = Get-TGFUniqueHardwareId
$message = "$timestamp`:$hardwareId"
$secret = $env:TGF_API_SECRET  # Or default fallback

$hmac = New-Object System.Security.Cryptography.HMACSHA256
$hmac.Key = [System.Text.Encoding]::UTF8.GetBytes($secret)
$signature = [Convert]::ToBase64String(
    $hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($message))
)
```

## Rate Limiting

- **30 requests per minute** per hardware ID
- HTTP 429 returned when exceeded
- Retry after 60 seconds

## Endpoints

### Health Check

```http
GET /health
```

**Response:**
```json
{
  "status": "ok",
  "version": "1.0.0",
  "timestamp": "2026-01-27T10:00:00Z"
}
```

---

### News

```http
GET /news
```

**Response:**
```json
{
  "news": [
    {
      "type": "update",
      "icon": "🚀",
      "title": "Version 5.0.2 Released",
      "titleDE": "Version 5.0.2 veröffentlicht",
      "date": "2026-01-27",
      "content": "Major infrastructure update...",
      "contentDE": "Großes Infrastruktur-Update..."
    }
  ],
  "lastUpdated": "2026-01-27T10:00:00Z"
}
```

---

### Leaderboard

#### Get Leaderboard

```http
GET /leaderboard?category=overall&limit=100
```

**Parameters:**

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `category` | string | `overall` | `overall`, `cpu`, `gpu`, `ram`, `disk`, `latency` |
| `limit` | int | `100` | Max entries (1-500) |
| `offset` | int | `0` | Pagination offset |

**Response:**
```json
{
  "success": true,
  "entries": [
    {
      "rank": 1,
      "nickname": "SpeedDemon",
      "score": 185000,
      "cpu": "AMD Ryzen 9 7950X",
      "gpu": "NVIDIA RTX 4090",
      "ram": "64GB DDR5",
      "timestamp": "2026-01-27T10:00:00Z"
    }
  ],
  "totalCount": 1500
}
```

#### Submit Score

```http
POST /leaderboard/submit
```

**Body:**
```json
{
  "nickname": "MyNickname",
  "score": 150000,
  "breakdown": {
    "cpu": 45000,
    "gpu": 50000,
    "ram": 25000,
    "disk": 20000,
    "latency": 10000
  },
  "system": {
    "cpu": "AMD Ryzen 9 7950X",
    "gpu": "NVIDIA RTX 4090",
    "ram": "64GB DDR5",
    "os": "Windows 11 Pro 23H2"
  },
  "tweakIds": ["tweak-1", "tweak-2"],
  "shareTweaks": true
}
```

---

### Plugins

#### Get Plugin Store

```http
GET /plugins?category=all&sort=downloads&search=
```

**Parameters:**

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `category` | string | `all` | Category filter |
| `sort` | string | `downloads` | `downloads`, `rating`, `newest` |
| `search` | string | | Search query |

**Response:**
```json
{
  "success": true,
  "plugins": [
    {
      "id": "mouse-optimizer",
      "name": "Mouse Optimizer Pro",
      "author": "TGF Team",
      "version": "1.2.0",
      "downloads": 15000,
      "rating": 4.8,
      "category": "gaming"
    }
  ],
  "totalCount": 50,
  "categories": {
    "gaming": { "name": "Gaming & FPS", "icon": "🎮" }
  }
}
```

---

### Updates

```http
GET /updates/check?version=5.0.2
```

**Response:**
```json
{
  "success": true,
  "updateAvailable": true,
  "latestVersion": "5.0.3",
  "downloadUrl": "https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/latest",
  "changelog": [
    "New feature X",
    "Fixed bug Y"
  ],
  "mandatory": false
}
```

---

## Error Responses

All errors follow this format:

```json
{
  "success": false,
  "error": "Error message",
  "code": "ERROR_CODE"
}
```

### Error Codes

| Code | HTTP | Description |
|------|------|-------------|
| `INVALID_SIGNATURE` | 401 | Authentication failed |
| `RATE_LIMITED` | 429 | Too many requests |
| `NOT_FOUND` | 404 | Resource not found |
| `VALIDATION_ERROR` | 400 | Invalid request data |
| `SERVER_ERROR` | 500 | Internal server error |

---

## Environment Variables

For custom deployments:

| Variable | Description | Default |
|----------|-------------|---------|
| `TGF_API_SECRET` | HMAC secret key | Built-in fallback |
| `TGF_API_URL` | Custom API URL | `https://tp5.tgfsense.work` |

---

## PowerShell Examples

### Fetch News

```powershell
$news = Get-TGFNews -ForceRefresh
foreach ($item in $news.news) {
    Write-Host "$($item.icon) $($item.title)"
}
```

### Submit Benchmark

```powershell
$result = Submit-TGFBenchmarkAPI -Nickname "MyName" -Score 150000 -Breakdown @{
    cpu = 45000; gpu = 50000; ram = 25000; disk = 20000; latency = 10000
}
if ($result.Success) {
    Write-Host "Rank: $($result.Rank)"
}
```

---

**Full Documentation:** [thegeekfreaks.de/tgf5](https://thegeekfreaks.de/tgf5)  
**Discord:** [discord.gg/thegeekfreaks](https://discord.gg/thegeekfreaks)
