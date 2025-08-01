fx_version 'cerulean'
game { 'gta5', 'rdr3' }

author 'ByteBrush Studios'
description 'Advanced FXServer Performance Monitoring Tool with Modular Architecture'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
repository 'https://github.com/ByteBrushStudios/SpikeGuard'
version '1.0.0'

server_scripts {
    'config.lua',
    'modules/version.lua',
    'modules/performance.lua',
    'modules/profiler.lua',
    'modules/filemanager.lua',
    'monitors/resources.lua',
    'main.lua'
}

server_exports {
    'GetMemoryUsage',
    'GetHitchWarning', 
    'GetPlayersCount',
    'GetServerUptime',
    'GetServerMetrics',
    'ForceProfilerDump',
    'GetVersionInfo',
    'GetPerformanceState',
    'ReportHitch'
}

lua54 'yes'
use_experimental_fxv2_oal 'yes'

provides {
    'performance-monitoring',
    'server-diagnostics',
    'version-checking'
}
