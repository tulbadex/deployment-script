# DevOps Intern Stage 1 Task - Automated Deployment Script

A robust, production-grade Bash script that automates the setup, deployment, and configuration of Dockerized applications on remote Linux servers.

## 🚀 Features

- **Interactive Parameter Collection**: Validates user inputs for Git repository, SSH credentials, and deployment settings
- **Repository Management**: Clones repositories with PAT authentication and handles branch switching
- **Remote Environment Setup**: Automatically installs Docker, Docker Compose, and Nginx on target servers
- **Dockerized Deployment**: Supports both Dockerfile and docker-compose.yml deployments
- **Nginx Reverse Proxy**: Automatically configures Nginx to proxy traffic to the application
- **Comprehensive Validation**: Tests SSH connectivity, container health, and endpoint accessibility
- **Error Handling**: Robust error handling with meaningful exit codes and logging
- **Idempotent Operations**: Safe to re-run without breaking existing deployments
- **Cleanup Functionality**: Complete removal of deployed resources when needed

## 📋 Prerequisites

- Bash shell (Linux/macOS/WSL)
- SSH client
- Git
- Internet connectivity
- SSH key pair for remote server access
- Remote Linux server (Ubuntu/Debian recommended)

## 🛠️ Usage

### Basic Deployment

```bash
chmod +x deploy.sh
./deploy.sh
```

### Cleanup Deployment

```bash
./deploy.sh --cleanup
```

### Help

```bash
./deploy.sh --help
```

## 📝 Input Parameters

The script will prompt for the following parameters:

1. **Git Repository URL**: HTTPS or SSH URL to your Git repository
2. **Personal Access Token (PAT)**: GitHub/GitLab PAT for repository access
3. **Branch Name**: Target branch (defaults to 'main')
4. **SSH Username**: Username for remote server access
5. **Server IP Address**: IP address of the target server
6. **SSH Key Path**: Path to SSH private key (defaults to ~/.ssh/id_rsa)
7. **Application Port**: Internal container port for the application

## 🔧 What the Script Does

### 1. Parameter Collection & Validation
- Validates Git repository URL format
- Ensures SSH key file exists
- Validates IP address and port number formats
- Securely collects PAT without echoing to terminal

### 2. Repository Management
- Clones repository using PAT authentication
- Handles existing repositories by pulling latest changes
- Switches to specified branch
- Validates presence of Dockerfile or docker-compose.yml

### 3. Remote Environment Preparation
- Tests SSH connectivity
- Updates system packages
- Installs Docker and Docker Compose if missing
- Installs and configures Nginx
- Starts and enables required services

### 4. Application Deployment
- Transfers project files using rsync
- Stops existing containers gracefully
- Builds and runs new containers
- Supports both Docker and Docker Compose workflows
- Validates container health

### 5. Nginx Configuration
- Creates reverse proxy configuration
- Forwards HTTP traffic from port 80 to application port
- Enables SSL-ready configuration
- Tests and reloads Nginx configuration

### 6. Deployment Validation
- Verifies Docker service status
- Checks container health and logs
- Tests local and external connectivity
- Provides comprehensive deployment status

## 📊 Logging

- All operations are logged with timestamps
- Log files are created with format: `deploy_YYYYMMDD_HHMMSS.log`
- Different log levels: INFO, WARN, ERROR, SUCCESS
- Colored output for better readability

## 🔒 Security Features

- PAT is handled securely without logging
- SSH key validation before connection attempts
- StrictHostKeyChecking disabled for automation (configurable)
- No hardcoded credentials in the script

## 🔄 Idempotency

The script is designed to be idempotent:
- Safely handles existing repositories
- Gracefully stops/removes old containers
- Updates existing Nginx configurations
- Can be re-run without breaking existing setups

## 🧹 Cleanup

The cleanup functionality removes:
- Docker containers and images
- Nginx configuration files
- Application files on remote server
- Local repository clone

## 🚨 Error Handling

- Comprehensive error checking at each step
- Meaningful error messages and exit codes
- Automatic cleanup on script failure
- Trap functions for unexpected errors

## 📁 File Structure

```
DevOps/
├── deploy.sh              # Main deployment script
├── README.md              # This documentation
└── deploy_*.log           # Generated log files
```

## 🔧 Troubleshooting

### Common Issues

1. **SSH Connection Failed**
   - Verify SSH key permissions (chmod 600)
   - Check server IP and username
   - Ensure SSH service is running on target server

2. **Docker Build Failed**
   - Verify Dockerfile exists and is valid
   - Check for missing dependencies in Dockerfile
   - Ensure sufficient disk space on remote server

3. **Nginx Configuration Error**
   - Check if port is already in use
   - Verify Nginx syntax with `nginx -t`
   - Check firewall settings for port 80

4. **Container Not Starting**
   - Check Docker logs: `docker logs <container_name>`
   - Verify application port configuration
   - Ensure all required environment variables are set

## 🤝 Contributing

This script follows DevOps best practices:
- POSIX-compliant Bash scripting
- Comprehensive error handling
- Detailed logging and validation
- Production-ready deployment patterns

## 📄 License

This project is part of the HNG 13 DevOps Internship program.

## 🎯 Task Completion Checklist

- ✅ Interactive parameter collection with validation
- ✅ Git repository cloning with PAT authentication
- ✅ Remote environment preparation (Docker, Nginx installation)
- ✅ Dockerized application deployment
- ✅ Nginx reverse proxy configuration
- ✅ Comprehensive deployment validation
- ✅ Error handling and logging
- ✅ Idempotent operations
- ✅ Cleanup functionality
- ✅ POSIX-compliant Bash script
- ✅ Production-grade implementation