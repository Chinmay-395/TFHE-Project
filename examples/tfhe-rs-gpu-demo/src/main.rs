// GPU counterpart to examples/tfhe-rs-demo.
//
// Same 5 + 3 = 8 check, but the server key is moved onto the GPU and the
// homomorphic add is timed, so this doubles as the smoke test that the CUDA
// backend was compiled in and actually runs on whatever card is present.
//
//   cargo run --release --features gpu    // GPU
//   cargo run --release                   // CPU, same code path otherwise

use std::time::Instant;

use tfhe::prelude::*;
use tfhe::{set_server_key, ClientKey, CompressedServerKey, ConfigBuilder, FheUint8};

const WARMUPS: usize = 3;
const RUNS: usize = 20;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let backend = if cfg!(feature = "gpu") { "GPU" } else { "CPU" };
    println!("Backend: {backend}");

    let config = ConfigBuilder::default().build();

    let t0 = Instant::now();
    let client_key = ClientKey::generate(config);
    let compressed_server_key = CompressedServerKey::new(&client_key);
    println!("Key generation: {:.3} ms", t0.elapsed().as_secs_f64() * 1e3);

    // Decompressing to the GPU is where the bootstrap key is uploaded to VRAM.
    // It is a one-time cost, and a large one -- the BSK is hundreds of MB.
    let t1 = Instant::now();
    #[cfg(feature = "gpu")]
    let server_key = compressed_server_key.decompress_to_gpu();
    #[cfg(not(feature = "gpu"))]
    let server_key = compressed_server_key.decompress();
    println!(
        "Server key -> {backend}: {:.3} ms",
        t1.elapsed().as_secs_f64() * 1e3
    );

    set_server_key(server_key);

    let a = FheUint8::encrypt(5u8, &client_key);
    let b = FheUint8::encrypt(3u8, &client_key);

    for _ in 0..WARMUPS {
        let _ = &a + &b;
    }

    let mut timings = Vec::with_capacity(RUNS);
    let mut c = &a + &b;
    for _ in 0..RUNS {
        let start = Instant::now();
        c = &a + &b;
        timings.push(start.elapsed().as_secs_f64());
    }

    timings.sort_by(f64::total_cmp);
    println!(
        "Homomorphic add over {RUNS} runs: median = {:.3} ms, min = {:.3} ms, max = {:.3} ms",
        timings[RUNS / 2] * 1e3,
        timings[0] * 1e3,
        timings[RUNS - 1] * 1e3
    );

    let result: u8 = c.decrypt(&client_key);
    println!("5 + 3 = {result}");

    assert_eq!(result, 8);
    println!("TFHE-rs {backend} demo OK");

    Ok(())
}
