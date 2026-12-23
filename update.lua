-- Aktualisiert Poker-Dateien ohne Spielstaende oder vorhandene Einstellungen zu loeschen.
local ROOT='https://raw.githubusercontent.com/Aziankevvv/Poker/main/'
local RELEASES={
  ['poker_table.lua']='-- POKER_RELEASE=8x6-1',
  ['poker_felt.lua']='-- POKER_RELEASE=8x6-1',
  ['poker_engine.lua']='-- POKER_RELEASE=8x6-1',
  ['poker_draw.lua']='-- POKER_RELEASE=8x6-1',
  ['poker_player.lua']='-- POKER_RELEASE=8x6-1',
  ['poker_guard.lua']='-- POKER_RELEASE=20261215-1',
  ['poker_recover.lua']='-- POKER_RELEASE=8x6-1',
  ['poker_guide.lua']='-- POKER_RELEASE=8x6-1',
}
local modes={
  ['1']={'poker_table.lua','poker_felt.lua','poker_engine.lua','poker_draw.lua','poker_guard.lua','poker_recover.lua'},
  ['2']={'poker_player.lua','poker_draw.lua','poker_guard.lua'},
  ['3']={'poker_guide.lua','poker_guard.lua'},
}
print('POKER UPDATE')
print('Vorher laufende Hand beenden und Pokerprogramme stoppen.')
print('1 = Hauptcomputer, 2 = Spielercomputer, 3 = Anleitung')
write('Auswahl: ')
local mode=read()
local files=modes[mode]
if not files then error('Ungueltige Auswahl. Nichts geaendert.',0) end
if not http or not http.get then error('HTTP ist deaktiviert. Nichts geaendert.',0) end
local configFile=mode=='1' and 'poker_table.lua' or (mode=='2' and 'poker_player.lua' or 'poker_guide.lua')
if not fs.exists(configFile) then error(configFile..' fehlt. Update im richtigen Ordner starten.',0) end
local function readFile(path)
  local f=assert(fs.open(path,'r'),'Kann Datei nicht lesen: '..path)
  local s=f.readAll(); f.close(); return s
end
local oldConfig=readFile(configFile)
local function replaceTable(source,key,required)
  local old=oldConfig:match('local%s+'..key..'%s*=%s*(%b{})')
  if not old then if required then error('Einstellung '..key..' fehlt. Nichts geaendert.',0) end; return source end
  local result,n=source:gsub('local%s+'..key..'%s*=%s*%b{}',function() return 'local '..key..'='..old end,1)
  if n~=1 then error('Neue Einstellung '..key..' nicht gefunden. Nichts geaendert.',0) end
  return result
end
local function replaceScalar(source,key,required)
  local value=oldConfig:match('local%s+'..key..'%s*=%s*([^\r\n]+)')
  if not value then if required then error('Einstellung '..key..' fehlt. Nichts geaendert.',0) end; return source end
  value=value:gsub('%s*%-%-.*$',''):match('^%s*(.-)%s*$')
  local valid
  if key=='SERVER_ID' then valid=value:match('^%d+$')
  else valid=(key=='MONITOR' and value=='nil') or value:match("^'[%w_:%-]+'$") or value:match('^"[%w_:%-]+"$') end
  if not valid then error('Einstellung '..key..' ist ungewoehnlich. Update ohne Aenderung abgebrochen.',0) end
  local result,n=source:gsub('local%s+'..key..'%s*=%s*[^\r\n]+',function() return 'local '..key..'='..value end,1)
  if n~=1 then error('Neue Einstellung '..key..' nicht gefunden. Nichts geaendert.',0) end
  return result
end
local incoming={}
for _,name in ipairs(files) do
  local tmp='.poker_update_'..name
  if fs.exists(tmp) then error('Alte temporaere Datei vorhanden: '..tmp..'. Update abgebrochen.',0) end
  print('Lade '..name..' ...')
  local response,err=http.get(ROOT..name)
  if not response then error('Download fehlgeschlagen: '..tostring(err)..'. Nichts geaendert.',0) end
  local code=response.getResponseCode and response.getResponseCode() or 200
  local text=response.readAll(); response.close()
  if code~=200 or not text or text=='' then error('Ungueltige Antwort fuer '..name..'. Nichts geaendert.',0) end
  if not text:find(RELEASES[name],1,true) then error('Neue Version von '..name..' fehlt auf GitHub. Nichts geaendert.',0) end
  if name=='poker_table.lua' then
    text=replaceTable(text,'CFG',true)
    text=replaceScalar(text,'PLAYER_MODEM',false)
    text=replaceTable(text,'PLAYER_COMPUTERS',false)
  elseif name=='poker_player.lua' then
    text=replaceScalar(text,'SERVER_ID',true)
    text=replaceScalar(text,'MODEM',true)
    text=replaceScalar(text,'MONITOR',true)
  end
  local valid,why=load(text,'@'..name)
  if not valid then error('Ungueltige Datei '..name..': '..tostring(why)..'. Nichts geaendert.',0) end
  incoming[#incoming+1]={name=name,tmp=tmp,content=text,existed=fs.exists(name)}
end
-- All downloads and configuration checks have succeeded before writing.
for _,item in ipairs(incoming) do
  local file=assert(fs.open(item.tmp,'w'),'Temporaere Datei kann nicht geschrieben werden')
  file.write(item.content); file.close()
end
for _,item in ipairs(incoming) do
  if item.existed then
    local index=1; local backup=item.name..'.bak'
    while fs.exists(backup) do index=index+1; backup=item.name..'.bak'..index end
    fs.copy(item.name,backup); item.backup=backup
    print('Sicherung: '..backup)
  end
end
for i,item in ipairs(incoming) do
  local ok,err=pcall(function()
    if item.existed then fs.delete(item.name) end
    fs.move(item.tmp,item.name)
  end)
  if not ok then
    for j=i,1,-1 do
      local prev=incoming[j]
      pcall(function()
        if fs.exists(prev.name) then fs.delete(prev.name) end
        if prev.backup then fs.copy(prev.backup,prev.name) end
      end)
    end
    error('Update abgebrochen: '..tostring(err)..'. Sicherungsdateien pruefen.',0)
  end
  print('Aktualisiert: '..item.name)
end
-- Backups are needed for rollback until every file has been replaced.
-- Remove only backups created by this update; older backups belong to the user.
for _,item in ipairs(incoming) do
  if item.backup then
    local ok,err=pcall(fs.delete,item.backup)
    if not ok then print('Update erfolgreich, Sicherung konnte nicht geloescht werden: '..item.backup..' ('..tostring(err)..')') end
  end
end
print('Fertig. Einstellungen und Spielstaende bleiben erhalten.')
print('Admin-Passwort: /poker_admin.txt auf diesem Computer anlegen.')
if mode=='1' then print('Plaetze anlernen am leeren Tisch: poker_table setup') end
print(mode=='1' and 'Start: poker_table' or (mode=='2' and 'Start: poker_player' or 'Start: poker_guide'))
