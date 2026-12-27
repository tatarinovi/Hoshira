//! One PipeWire output monitor feeds a single 30 Hz FFT for all screens.
use serde_json::json;
use std::{
    env,
    f32::consts::TAU,
    io::{self, Read, Write},
    os::unix::process::CommandExt,
    process::{Command, ExitCode},
};

const RATE: usize = 48000;
const HOP: usize = RATE / 30;
const N: usize = 4096;
const BANDS: usize = 128;

fn capture(sink: &str) -> io::Result<()> {
    // Replace this process with the recorder. Quickshell stops it directly;
    // closing the pipe also releases the analyser, even during a UI reload.
    let (reader, writer) = io::pipe()?;
    let mut analyser = Command::new(env::current_exe()?)
        .arg("spectrum")
        .stdin(reader)
        .spawn()?;
    let err = Command::new("pw-record")
        .args(["--target", sink, "--raw", "--format=s16", "--channels=2", "--rate=48000", "--latency=20ms"])
        .args(["--properties", "{ stream.capture.sink = true node.dont-fallback = true node.dont-reconnect = true node.dont-move = true }", "-"])
        .stdout(writer)
        .exec();
    let _ = analyser.wait();
    Err(err)
}

pub fn run(args: &[String]) -> ExitCode {
    let result = match args {
        [] => analyse(),
        [sink] if !sink.is_empty() && sink != "0" => capture(sink),
        _ => return ExitCode::FAILURE,
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) if e.kind() == io::ErrorKind::BrokenPipe => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("spectrum: {e}");
            ExitCode::FAILURE
        }
    }
}

struct Spectrum {
    // Left and right channels occupy the real and imaginary parts of one FFT.
    samples: Vec<(f32, f32)>,
    fft: Vec<(f32, f32)>,
    window: Vec<f32>,
    roots: Vec<(f32, f32)>,
    bins: [(usize, usize); BANDS],
}

impl Spectrum {
    fn new() -> Self {
        let bin =
            |i| 35.0 * (16000.0_f32 / 35.0).powf(i as f32 / BANDS as f32) * N as f32 / RATE as f32;
        Self {
            samples: vec![(0., 0.); N],
            fft: vec![(0., 0.); N],
            window: (0..N)
                .map(|i| 0.5 - 0.5 * (TAU * i as f32 / N as f32).cos())
                .collect(),
            roots: (0..N / 2)
                .map(|i| (-TAU * i as f32 / N as f32).sin_cos())
                .collect(),
            bins: std::array::from_fn(|i| (bin(i).floor() as usize, bin(i + 1).ceil() as usize)),
        }
    }

    fn transform(&mut self) -> [f32; BANDS] {
        for (i, (&(l, r), w)) in self.samples.iter().zip(&self.window).enumerate() {
            self.fft[i.reverse_bits() >> (usize::BITS - N.ilog2())] = (l * w, r * w);
        }
        let mut size = 2;
        while size <= N {
            for group in self.fft.chunks_exact_mut(size) {
                let (left, right) = group.split_at_mut(size / 2);
                for (i, (a, b)) in left.iter_mut().zip(right).enumerate() {
                    let (s, c) = self.roots[i * (N / size)];
                    let x = c * b.0 - s * b.1;
                    let y = s * b.0 + c * b.1;
                    *b = (a.0 - x, a.1 - y);
                    *a = (a.0 + x, a.1 + y);
                }
            }
            size *= 2;
        }
        self.bins.map(|(start, end)| {
            // Sum both halves to preserve stereo power, even in counterphase.
            let mut power = 0.0;
            for k in start..end {
                let (x, y) = self.fft[k];
                let (u, v) = self.fft[N - k];
                power += x * x + y * y + u * u + v * v;
            }
            let amplitude = power.sqrt() * 2.0 / N as f32;
            (amplitude * 4.).sqrt().min(1.)
        })
    }

    fn push(&mut self, pcm: &[u8]) -> (f32, [f32; BANDS], [f32; BANDS]) {
        self.samples.copy_within(HOP.., 0);
        let fresh = &mut self.samples[N - HOP..];
        let (mut l2, mut r2) = (0., 0.);
        for (sample, bytes) in fresh.iter_mut().zip(pcm.as_chunks::<4>().0) {
            let l = i16::from_ne_bytes([bytes[0], bytes[1]]) as f32 / 32768.;
            let r = i16::from_ne_bytes([bytes[2], bytes[3]]) as f32 / 32768.;
            *sample = (l, r);
            l2 += l * l;
            r2 += r * r;
        }
        let rms = ((l2 + r2) / (2 * HOP) as f32).sqrt();
        if rms < 0.00001 {
            self.samples.fill((0., 0.));
            return (0., [0.; BANDS], [0.; BANDS]);
        }
        let trace = std::array::from_fn(|i| {
            let part = &fresh[i * HOP / BANDS..(i + 1) * HOP / BANDS];
            part.iter()
                .map(|(l, r)| if l2 >= r2 { *l } else { *r })
                .sum::<f32>()
                / part.len() as f32
        });
        (rms, self.transform(), trace)
    }
}

fn analyse() -> io::Result<()> {
    let mut input = io::stdin().lock();
    let mut out = io::stdout().lock();
    let mut spectrum = Spectrum::new();
    let mut pcm = [0u8; HOP * 4];
    let mut silent = false;
    loop {
        if let Err(e) = input.read_exact(&mut pcm) {
            return if e.kind() == io::ErrorKind::UnexpectedEof {
                Ok(())
            } else {
                Err(e)
            };
        }
        let (volume, bands, waveform) = spectrum.push(&pcm);
        if volume == 0. && silent {
            continue;
        }
        silent = volume == 0.;
        let frame =
            json!({"volume":volume,"spectrum":bands.as_slice(),"waveform":waveform.as_slice()});
        writeln!(out, "{frame}")?;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn stereo_frequency_and_signed_trace() {
        let mut spectrum = Spectrum::new();
        for frequency in [110., 440., 5000.] {
            let mut frame = (0., [0.; BANDS], [0.; BANDS]);
            for step in 0..3 {
                let pcm: Vec<_> = (step * HOP..(step + 1) * HOP)
                    .flat_map(|i| {
                        let v = ((TAU * frequency * i as f32 / RATE as f32).sin() * 3000.) as i16;
                        [v, -v].into_iter().flat_map(i16::to_ne_bytes)
                    })
                    .collect();
                frame = spectrum.push(&pcm);
            }
            let (rms, bands, trace) = frame;
            assert!((0.05..0.08).contains(&rms));
            assert!(trace.iter().any(|&v| v < 0.) && trace.iter().any(|&v| v > 0.));
            let (peak, _) = bands
                .iter()
                .enumerate()
                .max_by(|a, b| a.1.total_cmp(b.1))
                .unwrap();
            let (lo, hi) = spectrum.bins[peak];
            let bin = (frequency * N as f32 / RATE as f32).round() as usize;
            assert!((lo..hi).contains(&bin), "{frequency}: {lo}..{hi}");
        }
        let silence = spectrum.push(&[0; HOP * 4]);
        assert_eq!(silence, (0., [0.; BANDS], [0.; BANDS]));
    }
}
