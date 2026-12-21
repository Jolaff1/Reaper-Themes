-- @noindex
-- Lower the volume of selected tracks by 0.5 dB
-- Usage: Actions > Show action list > New action > Load ReaScript...

local DB_CHANGE = -0.5

local function db_to_gain(db)
  return 10 ^ (db / 20)
end

local count = reaper.CountSelectedTracks(0)

if count == 0 then
  reaper.ShowMessageBox("No track selected.", "Lower volume by 0.5 dB", 0)
  return
end

reaper.Undo_BeginBlock()

for i = 0, count - 1 do
  local track = reaper.GetSelectedTrack(0, i)
  local current_vol = reaper.GetMediaTrackInfo_Value(track, "D_VOL")
  local new_vol = current_vol * db_to_gain(DB_CHANGE)
  reaper.SetMediaTrackInfo_Value(track, "D_VOL", new_vol)
end

reaper.Undo_EndBlock("Lower track volume by 0.5 dB", -1)
reaper.UpdateArrange()
reaper.TrackList_AdjustWindows(false)
