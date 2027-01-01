#!/usr/bin/env bash
# Optional offline feasibility probe. Extract only audited MIT routines from the
# pinned tree, never build a third-party workspace or read a real wallpaper.
set -euo pipefail
repo=${1:?pass a local Trendorin/yami v4.0.1 checkout}
rev=ee5955dbb50a4efaf84c0ad3842e7c9859e7d337
dir=$(mktemp -d)
trap 'rm -rf -- "$dir"' EXIT
source_lines() {
    git --no-replace-objects -C "$repo" show "$rev:shell/src/$1.rs" | sed -n "$2"
}
{
    git --no-replace-objects -C "$repo" show "$rev:shell/px/src/lib.rs" | sed -n "28,36p"
    echo 'mod cutout {'
    source_lines cutout '177,243p'
    echo '}'
    source_lines maskedit '127,378p'
    cat <<'RS'
fn main() {
    let (w,h)=(1024usize,576usize);
    let mut mask=vec![0u8;w*h];
    let center=w*(h/2)+w/2;
    let path=simplify_stroke(&[(128.,80.),(896.,80.),(896.,496.),(128.,496.)],1.);
    let poly=chaikin_closed(&path,2);
    let guide:Vec<_>=(0..w*h).map(|n| if n%w<w/2 {[255;3]} else {[0;3]}).collect();
    let mut times=vec![];
    for _ in 0..9 {
        mask.fill(0);
        let t=std::time::Instant::now();
        rasterize_polygon(&poly,w as i32,h as i32,&mut mask,true);
        assert_eq!((mask[0],mask[center]),(0,255));
        let original=mask.clone();
        for erase in [true,false] {
            paint_segment(&mut mask,w as i32,h as i32,(450.,288.),(570.,288.),8.,erase);
            assert_eq!(mask[center],if erase {0} else {255});
        }
        assert!(mask != original);
        mask.copy_from_slice(&original); // Exact undo requires a snapshot of the antialiased stroke.
        edge_aware_refine(&mut mask,&guide,w,h,3,2);
        assert_eq!((mask[0],mask[center]),(0,255));
        std::hint::black_box(&mask);
        times.push(t.elapsed().as_micros());
    }
    times.sort();
    let depth:Vec<u8>=(0..w*h).map(|n| (n%256) as u8).collect();
    let field=cutout::depth_mask(&depth);
    assert_eq!(field.len(),w*h);
    assert!(field[255]>field[0]);
    println!("YAMI_MASK_PASS 1024x576 median_us={} n=9",times[4]);
}
RS
} >"$dir/probe.rs"
rustc --edition=2024 -O "$dir/probe.rs" -o "$dir/probe"
"$dir/probe"
