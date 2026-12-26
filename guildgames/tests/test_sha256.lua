-- SHA-256 (Core/Base/Sha256.lua) against the published examples (FIPS 180-4 / NIST).
return {
    ["sha256: the published examples"] = function(harness)
        local hex = harness.addon().Sha256.Hex
        harness.equal(hex(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        harness.equal(hex("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        harness.equal(hex("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
        harness.equal(hex(("a"):rep(1000)), "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3")
    end,

    ["sha256: every length around a block boundary gives 64 hex characters, all different"] = function(harness)
        local hex, seen = harness.addon().Sha256.Hex, {}
        for length = 50, 130 do
            local result = hex(("x"):rep(length))
            harness.truthy(#result == 64 and result:match("^%x+$") and not seen[result], "length " .. length)
            seen[result] = true
        end
    end,
}
