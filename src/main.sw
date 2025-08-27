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
}

pub struct Configurables {
    buf: Buffer
}
impl Configurables {
    pub fn new() -> Self {
        Self { buf: Buffer::new() }
    }
    pub fn conf<T>(ref mut self, value: T) -> Configurables
    where
        T: AbiEncode
    {
        self.buf = value.abi_encode(self.buf);
        self
    }
    fn buffer(self) -> Buffer {
        self.buf
    }
}

pub fn conf() -> Configurables {
    Configurables::new()
}

pub struct RecBytes {
    buf: Bytes,
}

impl RecBytes {
    pub fn new(bytecode: Bytes) -> Self {
        Self { buf: bytecode }
    }
    pub fn configure(ref mut self, configurables: Configurables) {
        let confs_buf = configurables.buffer().as_raw_slice();

        self.buf.resize(self.buf.len() - confs_buf.len::<u8>(), 0);
        self.buf.append_raw_slice(confs_buf);
    }
    pub fn bytes(self) -> Bytes {
        self.buf
    }
    pub fn bytecode_hash(self) -> b256 {
        std::hash::sha256(self.buf)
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
    const INPUT: [u8;52] = [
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
        0xff, 0xff, 0xff, 0xff
    ];
    const OUTPUT: [u8;52] = [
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
    ];
    let mut input_bytes = Bytes::new();
    let mut output_bytes = Bytes::new();
    
    let mut i = 0;
    while i < 52 {
        input_bytes.push(INPUT[i]);
        output_bytes.push(OUTPUT[i]);
        i += 1;
    }
    
    let mut bytecode= RecBytes::new(input_bytes);
    let confs = Configurables::new()
        .conf(0x123456789ABCDEF0u64)
        .conf(0x123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0);
    bytecode.configure(confs);

    assert_eq(bytecode.bytes(), output_bytes);
}



