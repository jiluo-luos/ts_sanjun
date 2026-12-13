param([switch]$Undo)
$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot\..\..").Path
$file=Join-Path $root 'packages\freekill-core\Fk\Pages\Common\WaitingRoom.qml'
$original=[IO.File]::ReadAllText($file)
$start='            // ts_sanjun seats begin'
$end='            // ts_sanjun seats end'
$anchor='            playerid: model.id'
$block=@"
$start
            Loader {
              z: 9
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom
              id: tsSeatLoader
              property var tsRoom: Lua.client.settings
              active: tsRoom?.gameMode === "ts_bo5" && !!tsRoom?._mode?.tsCode?.trim() && !!model.screenName
              source: active ? Cpp.path + "/packages/ts_sanjun/Seat.qml" : ""
              onLoaded: {
                item.owner = Qt.binding(() => model.isOwner)
                item.config = Qt.binding(() => tsRoom?._mode)
              }
              Connections {
                target: infoContainer
                function onSettingsChanged() { tsSeatLoader.tsRoom = Lua.client.settings }
              }
            }
$end
"@
if ($Undo) {
  if (!$original.Contains($start)) { return }
  $i=$original.IndexOf($start)
  $j=$original.IndexOf($anchor,$i)
  if ($j -lt 0 -or $original.Substring($i,$j-$i).Trim() -ne $block.Trim()) { throw 'Seat patch has changed' }
  $updated=$original.Remove($i,$j-$i)
} else {
  if ($original.Contains($start)) { return }
  $i=$original.IndexOf($anchor,$original.IndexOf('AvatarCardItem {'))
  if ($i -lt 0) { throw 'WaitingRoom version mismatch' }
  $updated=$original.Insert($i,$block+"`n")
}
[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($false))
