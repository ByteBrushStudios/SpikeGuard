# 🛡️ SpikeGuard Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2025-07-25 - Initial Release 🚀

### ✨ Added

#### 🔧 FXServer Lua Resource (Modular Architecture)
- **Modular Design**
  - Separated components into dedicated modules (version, performance, profiler, filemanager)
  - Clean separation of concerns for better maintainability
  - Independent module testing and debugging capabilities
  - Improved code organization and extensibility

- **Automatic Version Checking**
  - GitHub API integration for release checking
  - Automatic update notifications on startup
  - Manual version check command (`spikeguard:version`)
  - Hourly scheduled version checks with rate limiting
  - Version information export for external resources

- **Enhanced Performance Monitoring**
  - Memory usage tracking with 0.01MB precision
  - Hitch detection using `GetConvarInt("hitch")`
  - Player count monitoring with `#GetPlayers()`
  - Server uptime calculation from start time
  - Consecutive hitch tracking and pattern detection
  - Performance analysis with severity levels and recommendations
  - Historical performance data with trends analysis (100-entry rolling window)

- **Advanced Profiler Integration**
  - Automatic profiler dumps when thresholds exceeded
  - Timestamped profiler files with comprehensive data
  - Server metrics collection (uptime, resource count, system info)
  - Integration with FXServer's built-in profiler commands
  - Cooldown protection to prevent profiler spam
  - Detailed system information and resource analysis

- **Robust File Operations**
  - Safe JSON file writing with error handling
  - Cross-platform directory creation and validation
  - Configurable file paths using FXServer APIs
  - UTF-8 encoded status files with proper formatting
  - File system statistics and health monitoring
  - Automatic directory structure creation

- **Enhanced Console Commands**
  - `spikeguard:status` - Detailed status report with performance analysis
  - `spikeguard:dump` - Force profiler dump generation (bypasses cooldown)
  - `spikeguard:reload` - Reload configuration and reset state
  - `spikeguard:version` - Manual version check against GitHub
  - `spikeguard:stats` - System statistics and performance trends

- **Extended Export Functions**
  - `GetMemoryUsage()` - Current memory usage in MB
  - `GetHitchWarning()` - Current hitch time in ms
  - `GetPlayersCount()` - Number of connected players
  - `GetServerUptime()` - Server uptime in seconds
  - `GetServerMetrics()` - Comprehensive server data
  - `ForceProfilerDump()` - Manual profiler dump trigger

#### 🤖 Discord Bot (Node.js)
- **Advanced File Watching**
  - Real-time monitoring using `chokidar` library
  - Intelligent change detection to prevent false alerts
  - Automatic file recovery and error handling
  - Cross-platform file system compatibility

- **Smart Alert System**
  - Multi-level alerts (warning/critical) with color coding
  - Cooldown protection to prevent alert spam (60s default)
  - Consecutive spike detection and escalation
  - Configurable thresholds matching FXServer settings

- **Rich Discord Integration**
  - Professional embeds with dynamic color coding
  - Comprehensive server information display
  - Profiler dump notifications with visual indicators
  - Support for role mentions and custom styling

- **Framework Features**
  - Slash command framework ready for extension
  - Event-driven architecture for external integration
  - Robust error handling with automatic reconnection
  - Comprehensive logging system with file rotation

#### 📊 Configuration & Data Management
- **Flexible Configuration**
  - JSON-based bot configuration with validation
  - Lua configuration with platform detection
  - Environment variable support for sensitive data
  - Hot-reload capabilities for threshold adjustments

- **Data Formats**
  - Structured JSON status files with timestamps
  - Comprehensive profiler dumps with analysis data
  - Human-readable log files with severity levels
  - Backward-compatible data formats

#### 🚀 Deployment & DevOps
- **Cross-Platform Support**
  - Windows batch startup script with validation
  - Linux/macOS shell script with error handling
  - Docker deployment configuration
  - PM2 ecosystem configuration for production

- **Testing Framework**
  - Comprehensive test suite with multiple scenarios
  - Alert logic validation with edge cases
  - File operation testing with error simulation
  - Configuration validation and sanity checks

- **Documentation**
  - Detailed README with step-by-step setup
  - Comprehensive deployment guide
  - Troubleshooting section with common issues
  - Performance tuning guidelines

### 🔧 Technical Specifications

#### Performance Metrics
- **FXServer Resource Overhead**: <5MB memory, <1% CPU
- **Discord Bot Resource Usage**: 50-100MB memory, <1% CPU
- **File I/O**: Minimal impact with 5-second intervals
- **Network Traffic**: ~1KB per alert, minimal during idle

#### Supported Platforms
- **FXServer**: All platforms (Windows/Linux tested)
- **Node.js**: Version 16.9.0+ required
- **Discord.js**: Version 14.14.1+ with full API support
- **File Systems**: NTFS, ext4, APFS compatibility

#### Dependencies
- **Core Dependencies**:
  - `discord.js@^14.14.1` - Discord API integration
  - `chokidar@^3.5.3` - File system monitoring
  - `fs` and `path` - Native Node.js file operations

- **Development Dependencies**:
  - `nodemon@^3.0.2` - Development auto-restart
  - Custom test framework for validation

### 🎯 Configuration Defaults
- **Monitoring Interval**: 5000ms (5 seconds)
- **Memory Warning**: 600MB
- **Memory Critical**: 1000MB  
- **Hitch Warning**: 200ms
- **Hitch Critical**: 500ms
- **Alert Cooldown**: 60000ms (60 seconds)
- **Profiler Dump Threshold**: 200ms

### 🔐 Security Features
- **Secure Token Handling**: Environment variable support
- **File Permission Validation**: Safe file operations
- **Error Boundary Protection**: Graceful failure handling
- **Input Validation**: Sanitized configuration parsing

### 🧪 Quality Assurance
- **Test Coverage**: Multi-scenario validation
- **Error Simulation**: Robust error handling testing
- **Performance Testing**: Resource usage validation
- **Configuration Testing**: Invalid input handling

---

## [Unreleased] - Future Enhancements

### 🔮 Planned Features
- **Web Dashboard**: Browser-based monitoring interface
- **Historical Analytics**: Performance trend analysis
- **Multi-Server Support**: Centralized monitoring for server clusters
- **Advanced Alerting**: Machine learning-based anomaly detection
- **REST API**: External integration capabilities
- **Slash Commands**: Full Discord command suite
- **Database Integration**: Persistent data storage
- **Performance Predictions**: Proactive alert system

### 🎯 Roadmap
- **v1.1.0**: Web dashboard and historical data
- **v1.2.0**: Multi-server monitoring support
- **v1.3.0**: Advanced analytics and ML integration
- **v2.0.0**: Complete rewrite with microservices architecture

---

## [Contributing Guidelines]

### 🔧 Development Setup
1. Fork the repository
2. Install dependencies: `npm install`
3. Copy configuration: `cp config.example.json config.json`
4. Run tests: `npm test`
5. Start development: `npm run dev`

### 📝 Contribution Standards
- Follow existing code style and conventions
- Add tests for new features
- Update documentation for any changes
- Ensure cross-platform compatibility
- Test on both Windows and Linux environments

### 🐛 Bug Report Template
- SpikeGuard version
- FXServer version and platform
- Node.js version
- Complete error logs
- Steps to reproduce
- Expected vs actual behavior

---

## [Support Information]

### 📞 Getting Help
- **GitHub Issues**: Bug reports and feature requests
- **Discord Server**: Community support and discussions
- **Documentation**: Comprehensive guides and tutorials
- **Email Support**: Technical assistance for enterprise users

### 🔍 Troubleshooting Resources
- **Debug Mode**: Enable verbose logging
- **Test Suite**: Validate configuration and setup
- **Console Commands**: Real-time diagnostics
- **Log Analysis**: Detailed error tracking

---

**Note**: This changelog follows semantic versioning. Breaking changes will result in major version increments, new features in minor increments, and bug fixes in patch increments.
