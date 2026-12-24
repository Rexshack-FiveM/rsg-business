fx_version 'cerulean'
game 'gta5'
name 'rsg-business'
author 'RexShack'
version '1.4.3'
repository 'https://github.com/Rexshack-FiveM/rsg-business'
description 'RSG player owned businesses for FiveM for GTA V Enhanced: buy a bar or a club, keep it stocked, hire staff, upgrade it and protect it'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/runs.lua', 'client/trouble.lua', 'client/band.lua', 'client/club.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/runs.lua', 'server/trouble.lua', 'server/guests.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'oxmysql' }
