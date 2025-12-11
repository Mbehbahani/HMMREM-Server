# Quick Deployment Commands

## Push to GitHub (First Time)

```powershell
# Navigate to your project
cd d:\Railway\HMMREM\HMMREM-Server

# Initialize Git (if needed)
git init

# Add all files
git add .

# Commit
git commit -m "Initial commit - Ready for Railway deployment"

# Add remote (replace YOUR-USERNAME with your GitHub username)
git remote add origin https://github.com/YOUR-USERNAME/HMMREM-Server.git

# Push to GitHub
git branch -M main
git push -u origin main
```

## Deploy to Railway

1. **Go to Railway**: https://railway.app
2. **Login** with GitHub
3. **New Project** → **Deploy from GitHub repo**
4. **Select** your `HMMREM-Server` repository
5. **Wait** for automatic deployment (5-15 minutes)
6. **Generate Domain** in Settings → Networking
7. **Access** your API at `https://your-app.up.railway.app`

## Update Deployment

```powershell
# After making changes
git add .
git commit -m "Your update description"
git push

# Railway auto-deploys on push!
```

## Test Your API

```powershell
# Replace YOUR-DOMAIN with your Railway domain
$domain = "https://your-app.up.railway.app"

# Health check
Invoke-RestMethod "$domain/health"

# Get statistics
Invoke-RestMethod "$domain/statistics"

# Apollo 13 example
Invoke-RestMethod -Method POST "$domain/example/apollo13"
```

## View Your Deployment

- **API Docs**: `https://your-app.up.railway.app/__docs__/`
- **Health**: `https://your-app.up.railway.app/health`
- **Railway Dashboard**: `https://railway.app/dashboard`
