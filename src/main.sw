library;

use std::bytes::Bytes;
use std::tx::{GTF_TYPE, GTF_SCRIPT_SCRIPT_LENGTH, GTF_SCRIPT_SCRIPT, TX_TYPE_SCRIPT};
use std::inputs::input_predicate;

#[error_type]
pub enum RecErr {
    #[error(m = "Trying to read script bytecode when there is none")]
    NoScript: (),
    #[error(m = "Input has no predicate")]
    NoPredicate: (),
    #[error(m = "Configurable offset is too large")]
    OffsetTooLarge: u64
}

pub struct RecBytes {
    buf: Bytes,
}

impl RecBytes {
    pub fn new(bytecode: Bytes) -> Self {
        Self { buf: bytecode }
    }
    pub fn conf<T>(ref mut self, value: T, offset: u64) -> Self
    where
        T: AbiEncode,
     {
        if offset > self.buf.len() {
            panic RecErr::OffsetTooLarge(offset);
        }
        let mut conf_buf = Buffer::new();
        conf_buf = value.abi_encode(conf_buf);
        let conf_buf = conf_buf.as_raw_slice();

        conf_buf.ptr().copy_bytes_to(
            self.buf.ptr().add_uint_offset(offset),
            conf_buf.len::<u8>(),
        );
        self
    }
    pub fn bytes(self) -> Bytes {
        self.buf
    }
    pub fn bytecode_hash(self) -> b256 {
        std::hash::sha256(self.buf)
    }
    pub fn bytecode_root(self) -> b256 {
        bytecode::_compute_bytecode_root(self.buf.as_raw_slice())
    }
    pub fn predicate_root(self) -> b256 {
        bytecode::_predicate_address_from_root(self.bytecode_root()).bits()
    }
}
pub fn current_script() -> Result<RecBytes, RecErr> {
    if __gtf::<u8>(0, GTF_TYPE) != TX_TYPE_SCRIPT {
        return Err(RecErr::NoScript);
    }
    let len = __gtf::<u64>(0, GTF_SCRIPT_SCRIPT_LENGTH);
    let ptr = __gtf::<raw_ptr>(0, GTF_SCRIPT_SCRIPT);
    let buf = Bytes::from(raw_slice::from_parts::<u8>(ptr, len));

    Ok(RecBytes::new(buf))
}

pub fn predicate_from_input(input_index: u64) -> Result<RecBytes, RecErr> {
    match input_predicate(input_index) {
        Some(bytes) => Ok(RecBytes::new(bytes)),
        None => Err(RecErr::NoPredicate),
    }
}

// TODO: test
pub fn contract_from_id(id: ContractId) -> RecBytes {
    let len = asm(load_target: id, length) {
        csiz length load_target;
        length: u64
    };
    let ptr = asm(
        load_target: id,
        length: len,
        buf,
    ) {
        move buf ssp;
        ldc load_target zero length i0;
        buf: raw_ptr
    };

    let buf = Bytes::from(raw_slice::from_parts::<u8>(ptr, len));

    RecBytes::new(buf)
}


#[test]
fn test_configure() {
    const INPUT: [u8;60] = [
        0x47, 0x00, 0x00, 0x00, // NOOP
        0x00, 0x00, 0x00, 0x00, // 0xEEu64
        0x00, 0x00, 0x00, 0xee, //
        0x00, 0x00, 0x00, 0x00, // 0xFFu64
        0x00, 0x00, 0x00, 0xff,
        0xff, 0xff, 0xff, 0xff, // 0xFF...FFb256
        0xff, 0xff, 0xff, 0xff,
        0xff, 0xff, 0xff, 0xff,
        0xff, 0xff, 0xff, 0xff,
        0xff, 0xff, 0xff, 0xff,
        0xff, 0xff, 0xff, 0xff,
        0xff, 0xff, 0xff, 0xff,
        0xff, 0xff, 0xff, 0xff,
        0xff, 0x00, 0x00, 0x00, // 0xFFu8
        0x00, 0x00, 0x00, 0x00,
    ];
    const OUTPUT: [u8;60] = [
        0x47, 0x00, 0x00, 0x00, // NOOP
        0x00, 0x00, 0x00, 0x00, // 0xEEu64
        0x00, 0x00, 0x00, 0xee, //
        0x12, 0x34, 0x56, 0x78, // 0xFFu64
        0x9A, 0xBC, 0xDE, 0xf0,
        0x12, 0x34, 0x56, 0x78, // 0x123456789ABCDEF0u64
        0x9A, 0xBC, 0xDE, 0xf0,
        0x12, 0x34, 0x56, 0x78, // 0x123...DEF0b256
        0x9A, 0xBC, 0xDE, 0xf0,
        0x12, 0x34, 0x56, 0x78,
        0x9A, 0xBC, 0xDE, 0xf0,
        0x12, 0x34, 0x56, 0x78,
        0x9A, 0xBC, 0xDE, 0xf0,
        0xAA, 0x00, 0x00, 0x00, // 0xAAu8
        0x00, 0x00, 0x00, 0x00,
    ];
    let mut input_bytes = Bytes::new();
    let mut output_bytes = Bytes::new();
    
    let mut i = 0;
    while i < 60 {
        input_bytes.push(INPUT[i]);
        output_bytes.push(OUTPUT[i]);
        i += 1;
    }
    
    let mut bytecode = RecBytes::new(input_bytes);

    assert_eq(bytecode.bytes(), input_bytes);

    bytecode = bytecode
        .conf(0x123456789ABCDEF0u64, 12)
        .conf(0x123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0, 20)
        .conf(0xAAu8, 52);

    assert_eq(bytecode.bytes(), output_bytes);
}



