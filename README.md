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

The ABI file for this script should contain the following section (notice the offsets):

```json
{
  "configurables": [
      {
        "name": "A",
        "concreteTypeId": "1506e6f44c1d6291cdf46395a8e573276a4fa79e8ace3fc891e092ef32d1b0a0",
        "offset": 560,
        "indirect": false
      },
      {
        "name": "B",
        "concreteTypeId": "ec6a928f7c2f18c03e6759165e5b6f0fc93550c70ab08901c29bfebe1ea162e5",
        "offset": 568,
        "indirect": false
      }
    ]
}
```


You can load its bytecode during its execution, reconfigure it and get the resulting bytecode:
```sway
let bytecode = current_script()
  .unwrap()
  .conf(0x123456789ABCDEF0u64, 560)
  .conf(
    0x123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0,
    568,
  );
```
