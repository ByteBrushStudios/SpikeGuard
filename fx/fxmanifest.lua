fx_version 'cerulean'
game { 'gta5', 'rdr3' }

author 'ByteBrush Studios'
description 'Advanced FXServer Performance Monitoring Tool with Modular Architecture'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
repository 'https://github.com/ByteBrushStudios/SpikeGuard'
version '1.0.0'

-- Server Scripts Only (this is a server-side monitoring tool)
server_scripts {
    'config.lua',
    'modules/version.lua',
    'modules/performance.lua',
    'modules/profiler.lua',
    'modules/filemanager.lua',
    'main.lua'
}

-- Server data files
server_exports {
    'GetMemoryUsage',
    'GetHitchWarning', 
    'GetPlayersCount',
    'GetServerUptime',
    'GetServerMetrics',
    'ForceProfilerDump',
    'GetVersionInfo',
    'GetPerformanceState'
}

-- Metadata
lua54 'yes'
use_experimental_fxv2_oal 'yes'

-- Provide information about what this resource does
provides {
    'performance-monitoring',
    'server-diagnostics',
    'version-checking'
}
