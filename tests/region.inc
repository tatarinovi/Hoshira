action(){ quickshell ipc --pid "$shell_pid" call desktop "$@"; }
probe(){ quickshell ipc --pid "$shell_pid" call regionTest "$@"; }
state(){ [[ $(probe state) == "$1" ]]; }
saved(){ [[ $(probe saved) == *."$1" ]]; }
recording(){ [[ $(probe active) == true ]]; }
for operation in screenshot record;do
    action "$operation"
    until_ok state "$operation"
    sleep .25
    probe select
    if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture "$operation";fi
    if [[ $operation == screenshot ]]; then
        frozen=$(probe frozenPath)
        cp "$frozen" "$HOME/plain-frame.png"
    fi
    probe accept
    until_ok state ""
    if [[ $operation == record ]];then
        until_ok recording
        sleep 1.8
        action record
        until_ok saved webm
        [[ $(probe offer) == 'Копия до 20 МБ' ]]
    else
        until_ok saved png
        [[ -z $(probe offer) ]]
        original=$(probe saved)
    fi
    file=$(probe saved)
    [[ $(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$file") == "564,228" ]]
done
rgb(){ ffmpeg -v error -i "$1" -vf "format=rgb24,crop=$2" -frames:v 1 -f rawvideo -; }
frame_gone(){ [[ ! -e $frozen ]] && ! niri msg layers |grep -q hoshira-tools; }
until_ok frame_gone
rgb "$HOME/plain-frame.png" 564:228:165:155 >"$HOME/plain.rgb"
rgb "$original" 564:228:0:0 >"$HOME/export.rgb"
cmp "$HOME/plain.rgb" "$HOME/export.rgb"
action screenshot
until_ok state screenshot
frozen=$(probe frozenPath)
probe cancel
until_ok state ""
until_ok frame_gone
action screenshot
until_ok state screenshot
sleep .25
probe select
sleep .25
frozen=$(probe frozenPath)
cp "$frozen" "$HOME/marked-frame.png"
probe draw
echo "Editor marks $(probe marks)"
[[ $(probe marks) == arrow,rect,s7,blur:0 ]]
probe undo
[[ $(probe marks) == arrow,rect,s7:1 ]]
probe redo
[[ $(probe marks) == arrow,rect,s7,blur:0 ]]
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture annotations;fi
probe save
until_ok state ""
until_ok saved png
until_ok frame_gone
edited=$(probe saved)
rgb "$HOME/marked-frame.png" 564:228:165:155 >"$HOME/marked-reference.rgb"
rgb "$edited" 564:228:0:0 >"$HOME/marked.rgb"
python3 - "$HOME/marked-reference.rgb" "$HOME/marked.rgb" <<'PYTHON'
import sys
a,b = (open(p,'rb').read() for p in sys.argv[1:])
assert len(a)==len(b)==564*228*3
counts = dict(arrow=0, rect=0, text=0, blur=0, outside=0)
for y in range(228):
    for x in range(564):
        i=(y*564+x)*3
        if a[i:i+3]==b[i:i+3]:continue
        region='outside'
        if 110<=y<=200 and 20<=x<=535:region='blur'
        if 15<=y<=88:
            if 15<=x<=170:region='arrow'
            if 195<=x<=338:region='rect'
            if 365<=x<=435:region='text'
        counts[region]+=1
print('Rendered pixels',counts)
assert counts.pop('outside')==0 and min(counts.values())>40
PYTHON
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then cp "$edited" "$HOSHIRA_TEST_SHOTS/edited.png";fi
echo 'Region: screenshot, record, stop and dimensions OK'
