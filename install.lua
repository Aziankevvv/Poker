-- Erstinstallation fuer https://github.com/Aziankevvv/Poker
-- Keine vorhandenen Dateien oder Spielstaende werden ueberschrieben.
local ROOT = 'https://raw.githubusercontent.com/Aziankevvv/Poker/main/'
local modes = {
  ['1'] = {'poker_table.lua','poker_engine.lua','poker_draw.lua','poker_guard.lua','poker_recover.lua'},
  ['2'] = {'poker_player.lua','poker_draw.lua','poker_guard.lua'},
  ['3'] = {'poker_guide.lua','poker_guard.lua'},
}
print('TEXAS HOLD EM INSTALLATION')
print('1 = Tischcomputer')
print('2 = Spielercomputer')
print('3 = Poker-Anleitung')
write('Auswahl: ')
local mode=read()
local files=modes[mode]
if not files then error('Ungueltige Auswahl. Installation abgebrochen.',0) end
if not http or not http.get then error('HTTP ist deaktiviert. Serverkonfiguration pruefen.',0) end
for _,name in ipairs(files) do
  if fs.exists(name) then error('Datei existiert bereits: '..name..'. Keine Datei wurde ueberschrieben.',0) end
end
local contents={}
for _,name in ipairs(files) do
  print('Lade '..name..' ...')
  local response,err=http.get(ROOT..name)
  if not response then error('Download fehlgeschlagen: '..tostring(err)..'. Branch main, Internet/HTTP und Repository pruefen.',0) end
  local code=response.getResponseCode and response.getResponseCode() or 200
  local content=response.readAll(); response.close()
  if code~=200 or not content or content=='' then error('Ungueltige Antwort fuer '..name..' (HTTP '..tostring(code)..').',0) end
  local valid,why=load(content,'@'..name)
  if not valid then error('Ungueltige Lua-Datei '..name..': '..tostring(why),0) end
  contents[name]=content
end
for _,name in ipairs(files) do
  local f,err=fs.open(name,'w')
  if not f then error('Schreiben fehlgeschlagen: '..name..': '..tostring(err),0) end
  f.write(contents[name]); f.close()
  print('Installiert: '..name)
end
print('Installation abgeschlossen.')
if mode=='1' then
  print('Auf diesem Computer /poker_admin.txt mit dem Admin-Passwort anlegen.')
  print('Jetzt: edit poker_table.lua')
  print('Bank-ID 6829 ist voreingestellt. ATM-Name und Peripherien anpassen.')
  print('Danach: poker_table')
elseif mode=='2' then
  print('Auf diesem Computer /poker_admin.txt mit dem Admin-Passwort anlegen.')
  print('Jetzt: edit poker_player.lua')
  print('SERVER_ID auf die ID des Tischcomputers setzen; Modem/Monitor anpassen.')
  print('Danach: poker_player')
else
  print('Auf diesem Computer /poker_admin.txt mit dem Admin-Passwort anlegen.')
  print('Start: poker_guide')
  print('Bei mehreren Monitoren: poker_guide <Monitorname>')
end
