//! Undoes the x86 "branch converter" that generate.py applies to executable code before it is
//! compressed. The filter turns the relative targets of CALL (E8) and JMP (E9) instructions into
//! absolute ones, which repeat far more often, so the compressor finds many more matches.
//!
//! This is a port of liblzma's `simple/x86.c` (public domain), the same code as `bcj_x86.py`.
//! `bcj_x86.py` was checked against xz itself: both produce byte-identical output.
//! It must stay in step with `is_code_file` in generate.py and with `is_code_file` below.

use crate::bin_reader::normalize_path;

/// Files that generate.py passed through the filter. Anything else is stored as it was.
pub(crate) fn is_code_file(path: &str) -> bool {
    let path = normalize_path(path);
    path.ends_with(".dll") || path.ends_with(".exe") || path.ends_with("data/app.so")
}

const ALLOWED: [bool; 8] = [true, true, true, false, true, false, false, false];
const BIT_NUM: [u32; 8] = [0, 1, 2, 2, 3, 3, 3, 3];

fn is_msbyte(b: u8) -> bool {
    b == 0x00 || b == 0xFF
}

fn convert(buf: &mut [u8], encoding: bool) {
    if buf.len() <= 4 {
        return;
    }
    let limit = buf.len() - 4;
    let mut prev_pos = usize::MAX;
    let mut prev_mask: u32 = 0;
    let mut i = 0usize;
    while i < limit {
        if buf[i] & 0xFE != 0xE8 {
            i += 1;
            continue;
        }
        let gap = i.wrapping_sub(prev_pos);
        if gap > 3 {
            prev_mask = 0;
        } else {
            prev_mask = (prev_mask << (gap - 1)) & 7;
            if prev_mask != 0 {
                let b = buf[i + 4 - BIT_NUM[prev_mask as usize] as usize];
                if !ALLOWED[prev_mask as usize] || is_msbyte(b) {
                    prev_pos = i;
                    prev_mask = (prev_mask << 1) | 1;
                    i += 1;
                    continue;
                }
            }
        }
        prev_pos = i;
        if is_msbyte(buf[i + 4]) {
            let mut src = u32::from_le_bytes([buf[i + 1], buf[i + 2], buf[i + 3], buf[i + 4]]);
            let mut dest;
            loop {
                let here = (i as u32).wrapping_add(5);
                dest = if encoding {
                    src.wrapping_add(here)
                } else {
                    src.wrapping_sub(here)
                };
                if prev_mask == 0 {
                    break;
                }
                let j = BIT_NUM[prev_mask as usize] * 8;
                let b = (dest >> (24 - j)) as u8;
                if !is_msbyte(b) {
                    break;
                }
                src = dest ^ ((1u32 << (32 - j)) - 1);
            }
            dest &= 0x01FF_FFFF;
            dest |= 0u32.wrapping_sub(dest & 0x0100_0000);
            buf[i + 1..i + 5].copy_from_slice(&dest.to_le_bytes());
            i += 5;
        } else {
            prev_mask = (prev_mask << 1) | 1;
            i += 1;
        }
    }
}

/// Restores the original bytes of a file that generate.py filtered.
pub(crate) fn decode(buf: &mut [u8]) {
    convert(buf, false);
}

#[cfg(test)]
pub(crate) fn encode(buf: &mut [u8]) {
    convert(buf, true);
}

#[cfg(test)]
mod tests {
    use super::*;

    const SOURCE: [u8; 30] = [
        144, 232, 16, 0, 0, 0, 144, 233, 240, 255, 255, 255, 232, 0, 1, 0, 0, 51, 192, 232, 232,
        5, 0, 0, 0, 195, 204, 204, 204, 204,
    ];
    // What bcj_x86.py (and xz) produce for SOURCE.
    const FILTERED: [u8; 30] = [
        144, 232, 22, 0, 0, 0, 144, 233, 252, 255, 255, 255, 232, 17, 1, 0, 0, 51, 192, 232, 0, 6,
        0, 0, 0, 195, 204, 204, 204, 204,
    ];

    #[test]
    fn matches_the_reference_vector() {
        let mut data = SOURCE;
        encode(&mut data);
        assert_eq!(data, FILTERED);
        decode(&mut data);
        assert_eq!(data, SOURCE);
        let mut data = FILTERED;
        decode(&mut data);
        assert_eq!(data, SOURCE);
    }

    #[test]
    fn round_trips_dense_branch_bytes_of_every_length() {
        // A cheap generator that is heavy on the bytes the filter cares about.
        let mut state = 0x1234_5678u32;
        let mut next = move || {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            (state >> 24) as u8
        };
        let alphabet = [0xE8u8, 0xE9, 0x00, 0xFF, 0x01, 0x7F, 0x80, 0x90];
        for len in 0..600usize {
            let original: Vec<u8> = (0..len)
                .map(|_| {
                    let r = next();
                    if r < 200 {
                        alphabet[(r % 8) as usize]
                    } else {
                        r
                    }
                })
                .collect();
            let mut data = original.clone();
            encode(&mut data);
            decode(&mut data);
            assert_eq!(data, original, "length {}", len);
        }
    }

    #[test]
    fn tiny_inputs_are_left_alone() {
        for len in 0..=4 {
            let mut data = vec![0xE8u8; len];
            decode(&mut data);
            assert_eq!(data, vec![0xE8u8; len]);
        }
    }

    #[test]
    fn only_code_files_are_filtered() {
        assert!(is_code_file("./librustdesk.dll"));
        assert!(is_code_file(".\\NA-Connect.exe"));
        assert!(is_code_file("./data/app.so"));
        assert!(!is_code_file("./data/icudtl.dat"));
        assert!(!is_code_file("./data/flutter_assets/assets/scam.png"));
        assert!(!is_code_file("./NA-Connect-Check-Network.ps1"));
    }
}
