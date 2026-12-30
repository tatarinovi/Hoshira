#!/bin/bash
# Функция reopen объявлена в make_body.sh. Кадры снимаются с открытой копии мастера.
capture_body() {
    local raw="$out/review/raw"
    mkdir -p "$raw"
    reopen body_render "$raw" color 1560
    reopen body_render "$raw" fitted 840
    reopen body_render "$raw" jersey 840
    reopen body_render "$raw" surface 840
    reopen body_render "$raw" level 1080
    reopen body_render "$raw" desk 318
    reopen body_render "$raw" port 1080
    reopen body_render "$raw" clay 1300
    reopen body_render "$raw" close 840
    reopen body_render "$raw" clayclose 840
    reopen body_render "$raw" anatomy 980
    reopen body_render "$raw" wire 1060
    if [[ "${VIDEO:-1}" == 1 ]]; then
        reopen body_render "$work/orbit" orbit 1200
        bash "$here/encode.sh" "$work/orbit" "$out/Naomi-body-360.mp4"
    fi
}

capture_before() {
    local before="$out/review/before"
    mkdir -p "$before"
    for pair in color:1560 clay:1300 close:840 clayclose:840 surface:840 jersey:840 fitted:840 level:1080; do
        blender_cli "$previous" -P "$here/body_render.py" -- "$before" "${pair%:*}" "${pair#*:}"
    done
}
