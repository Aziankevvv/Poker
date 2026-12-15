-- Nur nach manueller Pruefung der betreffenden Buchung auf dem Bankserver ausfuehren.
-- POKER_RELEASE=20261215-2
local function slot(n)
  local name='poker_state_'..n; if not fs.exists(name) then return nil end
  local f=assert(fs.open(name,'r')); local raw=f.readAll(); f.close()
  local ok,s=pcall(textutils.unserialize,raw)
  if ok and type(s)=='table' and type(s.seq)=='number' and type(s.players)=='table' then return s end
end
local a,b=slot(0),slot(1)
local state=(a and b and (a.seq>b.seq and a or b)) or a or b
assert(state and state.pending,'Keine offene Buchung gefunden')
local p=state.pending
print('OFFENE BUCHUNG: '..tostring(p.kind)..' Konto '..tostring(p.account)..' Betrag '..tostring(p.amount))
print('wit = Bank belastet, dep = Bank gutgeschrieben.')
print('Zuerst Bankprotokoll und Kontostand pruefen!')
print('Exakt JA tippen, wenn die Bank die Buchung ausgefuehrt hat.')
print('Exakt NEIN tippen, wenn sicher keine Buchung stattfand.')
print('Bei Unklarheit mit Ctrl+T abbrechen und Bankadministrator fragen.')
local answer=read()
if answer~='JA' and answer~='NEIN' then error('Abgebrochen; nichts geaendert.') end
if answer=='JA' then
  if p.kind=='wit' then
    assert(#state.players<4,'Tisch voll; manuelle Klaerung erforderlich')
    for _,v in ipairs(state.players) do assert(v.account~=p.account and v.client~=p.client,'Konto oder Computer bereits belegt') end
    for _,v in ipairs(state.parked or {}) do assert(v.account~=p.account,'Konto hat altes Guthaben; manuelle Klaerung erforderlich') end
    state.players[#state.players+1]={account=p.account,client=p.client,stack=p.amount,name=p.name or 'S'..p.account}
  elseif p.kind=='dep' then
    local records=p.parked and state.parked or state.players
    assert(records and records[p.index] and records[p.index].account==p.account and records[p.index].stack==p.amount,'Spielerstand stimmt nicht; manuelle Klaerung erforderlich')
    if not p.parked and state.buttonIndex and p.index<=state.buttonIndex then state.buttonIndex=state.buttonIndex-1 end
    table.remove(records,p.index)
  else error('Unbekannter Buchungstyp') end
  state.game=nil
end
state.pending=nil; state.seq=state.seq+1
local f=assert(fs.open('poker_state_'..(state.seq%2),'w')); f.write(textutils.serialize(state)); f.close()
print('Buchung geklaert. Tischprogramm kann gestartet werden.')
