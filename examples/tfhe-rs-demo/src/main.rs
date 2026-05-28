use tfhe::prelude::*;
use tfhe::{generate_keys, set_server_key, ConfigBuilder, FheUint8};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let config = ConfigBuilder::default().build();

    let (client_key, server_key) = generate_keys(config);
    set_server_key(server_key);

    let a = FheUint8::encrypt(5u8, &client_key);
    let b = FheUint8::encrypt(3u8, &client_key);

    let c = a + b;

    let result: u8 = c.decrypt(&client_key);
    println!("5 + 3 = {result}");

    assert_eq!(result, 8);
    println!("TFHE-rs demo OK");

    Ok(())
}
