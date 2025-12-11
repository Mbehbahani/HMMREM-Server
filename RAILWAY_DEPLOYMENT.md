# Railway Deployment Guide for HMM-REM API

This guide will help you deploy the HMM-REM API server to Railway from GitHub.

## Prerequisites

1. **GitHub Account**: Your code must be in a GitHub repository
2. **Railway Account**: Sign up at [railway.app](https://railway.app)
3. **Git**: Installed on your local machine

## Step 1: Prepare Your GitHub Repository

### 1.1 Initialize Git (if not already done)

```bash
cd d:\Railway\HMMREM\HMMREM-Server
git init
```

### 1.2 Add all files to Git

```bash
git add .
git commit -m "Initial commit - HMM-REM API ready for Railway deployment"
```

### 1.3 Create a GitHub repository

1. Go to [github.com](https://github.com) and log in
2. Click the "+" icon in the top-right corner
3. Select "New repository"
4. Name it (e.g., "HMMREM-Server")
5. Choose public or private
6. **DO NOT** initialize with README, .gitignore, or license (we already have these)
7. Click "Create repository"

### 1.4 Push to GitHub

```bash
# Replace <YOUR-USERNAME> with your GitHub username
git remote add origin https://github.com/<YOUR-USERNAME>/HMMREM-Server.git
git branch -M main
git push -u origin main
```

## Step 2: Deploy to Railway

### 2.1 Create a Railway Account

1. Go to [railway.app](https://railway.app)
2. Click "Login" and sign in with your GitHub account
3. Authorize Railway to access your GitHub repositories

### 2.2 Create a New Project

1. Click "New Project" on your Railway dashboard
2. Select "Deploy from GitHub repo"
3. Choose your `HMMREM-Server` repository
4. Railway will automatically detect the `Dockerfile` and use it for deployment

### 2.3 Configure Environment Variables (Optional)

If you need to set any environment variables:

1. Go to your project in Railway
2. Click on the service (container)
3. Go to the "Variables" tab
4. Add any needed variables (e.g., custom configurations)

**Note**: Railway automatically sets the `PORT` environment variable, which our app uses.

### 2.4 Deploy

Railway will automatically:
- Build your Docker image using the `Dockerfile`
- Install all R dependencies from the `DESCRIPTION` file
- Start your API server
- Provide you with a public URL

## Step 3: Access Your Deployed API

### 3.1 Get Your Public URL

1. In your Railway project, click on the service
2. Go to the "Settings" tab
3. Scroll to "Networking"
4. Click "Generate Domain" to get a public URL (e.g., `your-app.up.railway.app`)

### 3.2 Test Your API

Once deployed, you can access:

- **Health Check**: `https://your-app.up.railway.app/health`
- **API Documentation**: `https://your-app.up.railway.app/__docs__/`
- **Available Statistics**: `https://your-app.up.railway.app/statistics`

### 3.3 Example API Usage

```bash
# Health check
curl https://your-app.up.railway.app/health

# Get available statistics
curl https://your-app.up.railway.app/statistics

# Fit a model (example with sample data)
curl -X POST https://your-app.up.railway.app/example/apollo13
```

## Step 4: Monitor and Maintain

### 4.1 View Logs

1. In Railway, click on your service
2. Go to the "Deployments" tab
3. Click on the latest deployment
4. View real-time logs

### 4.2 Update Your Deployment

When you make changes to your code:

```bash
# Make your changes, then commit and push
git add .
git commit -m "Description of your changes"
git push
```

Railway will automatically detect the push and redeploy your application.

### 4.3 Monitor Resources

- Railway provides metrics for CPU, memory, and network usage
- Free tier includes $5/month in usage credits
- Monitor your usage in the Railway dashboard

## Troubleshooting

### Build Fails

- Check the build logs in Railway
- Ensure all dependencies are listed in `DESCRIPTION`
- Verify the `Dockerfile` syntax

### API Not Responding

- Check if the service is running in Railway dashboard
- View logs for error messages
- Ensure `PORT` environment variable is being used correctly

### Memory Issues

- R packages can be memory-intensive
- Consider upgrading to a paid Railway plan if needed
- Monitor memory usage in Railway metrics

## Files Created for Deployment

- ✅ `Dockerfile` - Defines the container image
- ✅ `DESCRIPTION` - Lists R package dependencies
- ✅ `.dockerignore` - Excludes unnecessary files from Docker build
- ✅ `.gitignore` - Excludes files from Git
- ✅ `railway.json` - Railway-specific configuration
- ✅ `run_api.R` - Updated to use Railway's PORT environment variable

## Important Notes

1. **Data Files**: The `Apollo13_completeData.RData` file is included. If it's large (>100MB), consider:
   - Using Git LFS (Large File Storage)
   - Storing data externally (S3, etc.)
   - Loading data via API endpoints

2. **Build Time**: First deployment may take 5-15 minutes due to R package compilation

3. **Cold Starts**: Free tier services sleep after inactivity; first request may be slow

4. **Costs**: Monitor your Railway usage; free tier is $5/month credit

## Next Steps

- Set up custom domain (optional)
- Configure CI/CD for automated testing
- Add authentication if needed
- Set up monitoring and alerting
- Consider adding rate limiting for production use

## Support

For Railway-specific issues:
- Documentation: https://docs.railway.app
- Community: https://discord.gg/railway

For HMM-REM API issues:
- Check the logs in Railway
- Review the API documentation at `/__docs__/`
