# Reconf

Reconf is a library to manipulate bytecode and configurables of various Sway artifacts at runtime.

You can reconfigure contracts, predicates or scripts at runtime and obtain the resulting bytcode to use for hashing, deployment or any other use.

Given a script with some configurables:
```sway
script;

configurable {
    A: u64 = 42,
    B: b256 = b256::zero(),
}

// ...
```

You can load its bytecode during its execution, reconfigure it and get the resulting bytecode:
```sway

let mut bytecode = current_script();
let confs = Configurables::new()
  .conf(0x123456789ABCDEF0u64)
  .conf(0x123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0);
bytecode.configure(confs);
```
