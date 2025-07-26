# 🤝 Contributing to SpikeGuard

We love your input! We want to make contributing to SpikeGuard as easy and transparent as possible, whether it's:

- Reporting a bug
- Discussing the current state of the code
- Submitting a fix
- Proposing new features
- Becoming a maintainer

## 🚀 Quick Start for Contributors

### Prerequisites
- **Node.js** 16.9+ (for Discord bot development)
- **FXServer** (for Lua resource testing)
- **Git** for version control
- **Code Editor** (VS Code recommended with Lua extension)

### Development Setup

1. **Fork the Repository**
   ```bash
   git clone https://github.com/ByteBrushStudios/SpikeGuard.git
   cd SpikeGuard
   ```

2. **Set Up Discord Bot Development**
   ```bash
   cd discord-bot
   npm install
   cp config/config.example.json config/config.json
   # Edit config.json with your bot credentials
   ```

3. **Set Up FXServer Resource**
   - Copy `fx/` folder to your FXServer `resources/` directory
   - Add `ensure spikeguard` to your `server.cfg`
   - Test in development environment

## 📋 Development Workflow

### Branch Strategy
- `main` - Stable release branch
- `develop` - Development branch for new features
- `feature/*` - Feature development branches
- `hotfix/*` - Critical bug fixes

### Commit Convention
We use [Conventional Commits](https://www.conventionalcommits.org/):

```
type(scope): description

feat(discord): add new embed formatting
fix(lua): resolve memory leak in profiler
docs(readme): update installation instructions
style(lua): improve code formatting
refactor(modules): restructure performance module
test(discord): add unit tests for commands
chore(deps): update discord.js to latest
```

### Pull Request Process

1. **Create Feature Branch**
   ```bash
   git checkout -b feature/amazing-new-feature
   ```

2. **Make Your Changes**
   - Follow the coding standards below
   - Add tests if applicable
   - Update documentation

3. **Test Your Changes**
   ```bash
   # For Discord bot
   cd discord-bot && npm test
   
   # For FXServer resource
   # Test in development server environment
   ```

4. **Submit Pull Request**
   - Use descriptive title and clear description
   - Reference related issues
   - Include screenshots for UI changes
   - Ensure all checks pass

## 📝 Coding Standards

### Lua (FXServer Resource)

```lua
-- ✅ Good: Clear function names and comments
local function CalculateMemoryUsage()
    -- Get current memory usage with error handling
    local success, memory = pcall(collectgarbage, "count")
    if not success then
        return 0.0
    end
    return memory / 1024 -- Convert to MB
end

-- ✅ Good: Modular structure
local PerformanceModule = {}
PerformanceModule.Config = {
    updateInterval = 30000,
    memoryThreshold = 512.0
}

-- ❌ Avoid: Global variables and unclear names
mem = 0
function calc()
    mem = collectgarbage("count")
end
```

### JavaScript (Discord Bot)

```javascript
// ✅ Good: Clear async/await usage
async function sendPerformanceAlert(channel, data) {
    try {
        const embed = createPerformanceEmbed(data);
        await channel.send({ embeds: [embed] });
    } catch (error) {
        logger.error('Failed to send alert:', error);
    }
}

// ✅ Good: Proper error handling
const result = await performanceService.getData()
    .catch(error => {
        logger.error('Performance data fetch failed:', error);
        return null;
    });

// ❌ Avoid: Unhandled promises
performanceService.getData().then(data => {
    channel.send(data); // No error handling
});
```

### Documentation Standards

- **JSDoc** for JavaScript functions
- **Inline comments** for complex Lua logic
- **README updates** for new features
- **Changelog entries** for all changes

## 🐛 Bug Reports

Create bug reports using our [issue template](.github/ISSUE_TEMPLATE/bug_report.md):

### Include This Information:
- **Environment**: FXServer version, Node.js version, OS
- **Steps to reproduce**: Clear step-by-step instructions
- **Expected behavior**: What should happen
- **Actual behavior**: What actually happens
- **Logs**: Relevant error messages or console output
- **Configuration**: Sanitized config files (remove tokens!)

### Example Bug Report
```markdown
**Environment:**
- FXServer: 6734
- Node.js: 18.17.0
- OS: Ubuntu 20.04

**Steps to reproduce:**
1. Start FXServer with SpikeGuard
2. Run `spikeguard:status` command
3. Observe console output

**Expected:** Status information displayed
**Actual:** Error: "Cannot read property 'memory' of undefined"

**Logs:**
```
[ERROR] performance_monitor.lua:45: attempt to index a nil value
```
```

## 💡 Feature Requests

We track feature requests through [GitHub Issues](https://github.com/ByteBrushStudios/SpikeGuard/issues):

### Template for Feature Requests:
```markdown
**Feature Category:** [Discord Bot | FXServer Resource | Both]
**Priority:** [Low | Medium | High | Critical]

**Problem Statement:**
Describe the problem this feature would solve.

**Proposed Solution:**
Detailed description of your proposed solution.

**Alternative Solutions:**
Any alternative approaches you've considered.

**Additional Context:**
Screenshots, mockups, or examples.
```

## 🔧 Module Development Guidelines

### Creating New Modules

SpikeGuard uses a modular architecture. When adding new modules:

1. **Create Module File**
   ```lua
   -- fx/modules/your_module.lua
   local YourModule = {}
   
   -- Module configuration
   YourModule.Config = {
       setting1 = "default_value",
       setting2 = true
   }
   
   -- Module functions
   function YourModule.Initialize()
       -- Initialization logic
   end
   
   function YourModule.GetData()
       -- Data retrieval logic
   end
   
   return YourModule
   ```

2. **Register in fxmanifest.lua**
   ```lua
   server_scripts {
       'modules/your_module.lua',
       -- ... other modules
   }
   ```

3. **Document Module API**
   - Add exports to main script
   - Update README.md
   - Add usage examples

### Module Best Practices

- **Single Responsibility**: Each module should have one clear purpose
- **Error Handling**: Use `pcall` for potentially failing operations
- **Performance**: Avoid blocking operations in main thread
- **Configuration**: Make settings configurable via module config
- **Testing**: Include test functions for module validation

## 🧪 Testing Guidelines

### FXServer Resource Testing

```lua
-- Test function example
local function TestMemoryTracking()
    print("^3[SpikeGuard Test]^7 Testing memory tracking...")
    
    local memBefore = PerformanceModule.GetMemoryUsage()
    if not memBefore or memBefore <= 0 then
        print("^1[FAIL]^7 Memory tracking not working")
        return false
    end
    
    print("^2[PASS]^7 Memory tracking: " .. memBefore .. "MB")
    return true
end
```

### Discord Bot Testing

```javascript
// Jest test example
describe('Performance Embed', () => {
    test('should create valid embed for normal performance', () => {
        const data = {
            memory: 256.5,
            hitch: 0,
            players: 42,
            uptime: 86400
        };
        
        const embed = createPerformanceEmbed(data);
        
        expect(embed.title).toContain('Performance Status');
        expect(embed.color).toBe(0x00ff00); // Green for good performance
        expect(embed.fields).toHaveLength(4);
    });
});
```

## 📚 Documentation

### When to Update Documentation

- **New Features**: Update README, add examples
- **Configuration Changes**: Update config documentation
- **API Changes**: Update export function documentation
- **Breaking Changes**: Update migration guide

### Documentation Locations

- `README.md` - Main documentation and setup
- `docs/` - Detailed guides and tutorials
- Inline code comments - Function and logic documentation
- `CHANGELOG.md` - Version history and changes

## 🏆 Recognition

Contributors will be recognized in:
- README.md contributors section
- Release notes for significant contributions
- Special mentions for first-time contributors

## 📞 Getting Help

- **Discord**: Join our [Discord server](https://discord.gg/Vv2bdC44Ge)
- **Issues**: Use GitHub Issues for bugs and features
- **Discussions**: Use GitHub Discussions for questions
- **Email**: Contact maintainers at hey@bytebrush.dev

## 📄 License

By contributing, you agree that your contributions will be licensed under the MIT License.

---

**Thank you for contributing to SpikeGuard! 🛡️**

*Every contribution, no matter how small, makes SpikeGuard better for the entire FiveM and RedM community.*