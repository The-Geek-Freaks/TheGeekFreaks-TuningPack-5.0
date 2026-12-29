//! Frame statistics over already validated, chronologically ordered frame times.
//! All times and sums are in milliseconds. Errors use ERROR_INVALID_DATA (13).

const INVALID: u32 = 13;

/// Return fixed-layout statistics and up to 90 maxima of equal-duration bins.
/// A bin receives every frame whose time interval overlaps that bin.
/// The caller must suppress the recurring interval if any source rows were
/// unavailable, because this function sees only the filtered values.
pub fn series(samples: &[f64]) -> Result<[f64; 104], u32> {
    if samples.is_empty() || samples.iter().any(|v| !v.is_finite() || *v <= 0.0) {
        return Err(INVALID);
    }
    let mut sorted = samples.to_vec();
    // Values were checked for NaN, so this is a total numeric order here.
    sorted.sort_unstable_by(|a, b| a.partial_cmp(b).unwrap());
    let count = sorted.len();
    let mut sum = 0.0;
    let mut over33 = 0;
    let mut over50 = 0;
    for &value in &sorted {
        sum += value;
        if value > 33.3 {
            over33 += 1;
        }
        if value > 50.0 {
            over50 += 1;
        }
    }
    let low_count = ((count as f64 * 0.01).ceil() as usize).max(1);
    let tail_count = ((count as f64 / 1000.0).ceil() as usize).max(1);
    let low_sum: f64 = sorted[count - low_count..].iter().sum();
    let tail_sum: f64 = sorted[count - tail_count..].iter().sum();
    let median = if count % 2 == 1 {
        sorted[count / 2]
    } else {
        (sorted[count / 2 - 1] + sorted[count / 2]) / 2.0
    };
    let rank =
        |fraction: f64| sorted[((fraction * count as f64).ceil() as usize).saturating_sub(1)];
    let threshold = 33.3_f64.max(2.0 * median);
    if !sum.is_finite()
        || !median.is_finite()
        || !threshold.is_finite()
        || !low_sum.is_finite()
        || !tail_sum.is_finite()
        || !(1000.0 * count as f64 / sum).is_finite()
        || !(1000.0 * low_count as f64 / low_sum).is_finite()
        || !(1000.0 * tail_count as f64 / tail_sum).is_finite()
    {
        return Err(INVALID);
    }
    let bins = count.min(90);
    let mut output = [0.0_f64; 104];
    let (mut elapsed, mut previous, mut min_gap, mut max_gap, mut total_gap) =
        (0.0_f64, 0.0_f64, f64::MAX, 0.0_f64, 0.0_f64);
    let (mut spikes, mut inside) = (0usize, false);
    for &value in samples {
        if value > threshold && !inside {
            if spikes > 0 {
                let gap = elapsed - previous;
                min_gap = min_gap.min(gap);
                max_gap = max_gap.max(gap);
                total_gap += gap;
            }
            spikes += 1;
            previous = elapsed;
        }
        inside = value > threshold;
        let start = ((elapsed / sum * bins as f64).floor() as usize).min(bins - 1);
        elapsed += value;
        let end = (elapsed / sum * bins as f64).ceil();
        if end >= 1.0 {
            let last = ((end as usize) - 1).min(bins - 1);
            if start <= last {
                for bin in start..=last {
                    output[14 + bin] = output[14 + bin].max(value);
                }
            }
        }
    }
    if !elapsed.is_finite() || !total_gap.is_finite() {
        return Err(INVALID);
    }
    let mut interval = 0.0;
    if spikes >= 5 {
        let avg = total_gap / (spikes - 1) as f64;
        if min_gap >= 0.85 * avg && max_gap <= 1.15 * avg {
            interval = avg;
        }
    }
    output[..14].copy_from_slice(&[
        sum,
        median,
        rank(0.95),
        rank(0.99),
        rank(0.999),
        low_count as f64,
        low_sum,
        tail_count as f64,
        tail_sum,
        over33 as f64,
        over50 as f64,
        spikes as f64,
        interval,
        bins as f64,
    ]);
    if output.iter().any(|v| !v.is_finite()) {
        return Err(INVALID);
    }
    Ok(output)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn basic_metrics_and_nearest_rank() {
        let r = series(&[10.0, 20.0, 40.0, 60.0]).unwrap();
        assert_eq!(
            &r[..14],
            &[130.0, 30.0, 60.0, 60.0, 60.0, 1.0, 60.0, 1.0, 60.0, 2.0, 1.0, 0.0, 0.0, 4.0]
        );
        assert_eq!(&r[14..18], &[40.0, 40.0, 60.0, 60.0]);
    }

    #[test]
    fn tails_and_adjacent_spikes() {
        let mut v = vec![10.0; 1996];
        v.extend([35.0, 40.0, 50.0, 75.0]);
        let r = series(&v).unwrap();
        assert_eq!(r[4], 40.0);
        assert_eq!(r[7], 2.0);
        assert_eq!(r[8], 125.0);
        assert_eq!(r[11], 1.0);
        assert_eq!(r[13], 90.0);
    }

    #[test]
    fn recurring_spikes_follow_elapsed_time() {
        let mut v = Vec::new();
        for _ in 0..6 {
            v.extend(vec![10.0; 195]);
            v.push(50.0);
        }
        let r = series(&v).unwrap();
        assert_eq!(r[11], 6.0);
        assert_eq!(r[12], 2000.0);
        v[205] = 60.0;
        assert_eq!(series(&v).unwrap()[12], 0.0);
    }

    #[test]
    fn rejects_invalid_and_overflowing_inputs() {
        for v in [
            vec![],
            vec![0.0],
            vec![-1.0],
            vec![f64::NAN],
            vec![f64::INFINITY],
            vec![f64::MAX, f64::MAX],
            vec![f64::MIN_POSITIVE / 100000000.0],
        ] {
            assert_eq!(series(&v), Err(13));
        }
    }

    #[test]
    fn one_frame_and_overlapping_bins() {
        let r = series(&[20.0]).unwrap();
        assert_eq!(r[13], 1.0);
        assert_eq!(r[14], 20.0);
        assert!(r[15..].iter().all(|v| *v == 0.0));
        let r = series(&[1.0, 1.0, 98.0]).unwrap();
        assert_eq!(&r[14..17], &[98.0, 98.0, 98.0]);
    }
}
