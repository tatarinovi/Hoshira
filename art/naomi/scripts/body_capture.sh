#!/bin/bash
# Функция reopen объявлена в make_body.sh. Кадры снимаются с открытой копии мастера.
capture_body() {
    local raw="$out/review/raw"
    mkdir -p "$raw"
    reopen body_render "$raw" color 1560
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
