use ownership::process_all;

#[test]
fn every_item_is_processed_once() {
    let mut out = process_all((1..=50u64).collect(), 4, |n| n * 2);
    out.sort();
    assert_eq!(out, (1..=50u64).map(|n| n * 2).collect::<Vec<_>>());
}

#[test]
fn empty_input_returns_empty_output() {
    let out: Vec<u32> = process_all(Vec::new(), 2, |n: u32| n);
    assert!(out.is_empty());
}

#[test]
#[should_panic(expected = "workers deve ser >= 1")]
fn zero_workers_is_rejected() {
    let _ = process_all(vec![1], 0, |n: i32| n);
}
