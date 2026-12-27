fx_version 'cerulean'
game 'gta5'
name 'rsg-chopshop'
author 'RexShack'
version '1.0.1'
repository 'https://github.com/Rexshack-FiveM/rsg-chopshop'
description 'RSG chop shop for FiveM for GTA V Enhanced: bring a stolen street car to the garage, take it apart piece by piece, and sell the parts or keep them as scrap'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua' }
client_scripts { 'client/main.lua', 'client/work.lua' }
server_scripts { '@rsg-core/shared/economy.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory' }
