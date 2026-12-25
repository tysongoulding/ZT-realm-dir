local ADDON_NAME, NS = ...
if type(NS) ~= "table" then
    NS = {}
end

-- ============================================================================
-- ZT-realm-dir Post-Quantum Cryptographic Primitives (100% Pure Lua 5.1)
--   - FIPS 180-4 SHA-256 (zero external libs, zero bit-library dependency)
--   - Strict RFC 4648 Base64 Decoder
--   - NIST SP 800-208 / RFC 8554 LMS_SHA256_M32_H10 + LMOTS_SHA256_N32_W4
-- ============================================================================

local MOD32 = 4294967296
local floor = math.floor
local strbyte = string.byte
local strchar = string.char
local strsub = string.sub
local strformat = string.format
local tblconcat = table.concat

-- Precomputed 2D 8-bit XOR table (XOR8[a][b] = a xor b for 0..255)
local XOR8 = {}
do
    for a = 0, 255 do
        XOR8[a] = {}
    end
    XOR8[0][0] = 0
    local step = 1
    while step < 256 do
        for a = 0, step - 1 do
            local rowA = XOR8[a]
            local rowA2 = XOR8[a + step]
            for b = 0, step - 1 do
                local v = rowA[b]
                rowA[b + step] = v + step
                rowA2[b] = v + step
                rowA2[b + step] = v
            end
        end
        step = step * 2
    end
end

local function bxor3(x, y, z)
    local x0 = x % 256
    local xr = (x - x0) / 256
    local x1 = xr % 256
    xr = (xr - x1) / 256
    local x2 = xr % 256
    local x3 = (xr - x2) / 256

    local y0 = y % 256
    local yr = (y - y0) / 256
    local y1 = yr % 256
    yr = (yr - y1) / 256
    local y2 = yr % 256
    local y3 = (yr - y2) / 256

    local z0 = z % 256
    local zr = (z - z0) / 256
    local z1 = zr % 256
    zr = (zr - z1) / 256
    local z2 = zr % 256
    local z3 = (zr - z2) / 256

    return XOR8[XOR8[x0][y0]][z0]
        + XOR8[XOR8[x1][y1]][z1] * 256
        + XOR8[XOR8[x2][y2]][z2] * 65536
        + XOR8[XOR8[x3][y3]][z3] * 16777216
end

-- Algebraic bit-exact Ch(e, f, g) = (f + g - (e xor f) + (e xor g)) / 2
local function ch32(e, f, g)
    local e0 = e % 256
    local er = (e - e0) / 256
    local e1 = er % 256
    er = (er - e1) / 256
    local e2 = er % 256
    local e3 = (er - e2) / 256

    local f0 = f % 256
    local fr = (f - f0) / 256
    local f1 = fr % 256
    fr = (fr - f1) / 256
    local f2 = fr % 256
    local f3 = (fr - f2) / 256

    local g0 = g % 256
    local gr = (g - g0) / 256
    local g1 = gr % 256
    gr = (gr - g1) / 256
    local g2 = gr % 256
    local g3 = (gr - g2) / 256

    local r0 = XOR8[e0]
    local r1 = XOR8[e1]
    local r2 = XOR8[e2]
    local r3 = XOR8[e3]

    local diff = (r0[g0] - r0[f0])
        + (r1[g1] - r1[f1]) * 256
        + (r2[g2] - r2[f2]) * 65536
        + (r3[g3] - r3[f3]) * 16777216

    return (f + g + diff) * 0.5
end

-- Derive standard FIPS 180-4 initial hash values (first 8 primes) and
-- round constants (first 64 primes) from fractional parts of roots.
local H_INIT = {}
local K_ROUND = {}
do
    local primes = {}
    local candidate = 2
    while #primes < 64 do
        local isPrime = true
        for i = 1, #primes do
            local p = primes[i]
            if p * p > candidate then
                break
            end
            if candidate % p == 0 then
                isPrime = false
                break
            end
        end
        if isPrime then
            primes[#primes + 1] = candidate
        end
        candidate = candidate + 1
    end

    for i = 1, 8 do
        local frac = (primes[i] ^ 0.5) % 1
        H_INIT[i] = floor(frac * MOD32)
    end
    for i = 1, 64 do
        local frac = (primes[i] ^ (1 / 3)) % 1
        K_ROUND[i] = floor(frac * MOD32)
    end
end

local function packU32(val)
    local v = floor(val) % MOD32
    local b4 = v % 256
    v = (v - b4) / 256
    local b3 = v % 256
    v = (v - b3) / 256
    local b2 = v % 256
    local b1 = (v - b2) / 256
    return strchar(b1, b2, b3, b4)
end

local function packU16(val)
    local v = floor(val) % 65536
    local b2 = v % 256
    local b1 = (v - b2) / 256
    return strchar(b1, b2)
end

local function unpackU32(s, offset)
    local b1, b2, b3, b4 = strbyte(s, offset, offset + 3)
    if not b4 then
        return nil
    end
    return ((b1 * 256 + b2) * 256 + b3) * 256 + b4
end

-- Reusable 64-word schedule buffer
local W = {}

function NS.SHA256Bytes(msg)
    local data = tostring(msg or "")
    local origLen = #data
    local bitLen = origLen * 8

    -- Pad with 0x80, zero bytes to 56 mod 64, then 64-bit big-endian bit length
    local rem = (origLen + 1) % 64
    local padZeros = (rem <= 56) and (56 - rem) or (120 - rem)
    local hiLen = floor(bitLen / MOD32)
    local loLen = bitLen % MOD32
    local padded = data .. "\128" .. string.rep("\0", padZeros) .. packU32(hiLen) .. packU32(loLen)

    local h1 = H_INIT[1]
    local h2 = H_INIT[2]
    local h3 = H_INIT[3]
    local h4 = H_INIT[4]
    local h5 = H_INIT[5]
    local h6 = H_INIT[6]
    local h7 = H_INIT[7]
    local h8 = H_INIT[8]

    local totalLen = #padded
    local pos = 1
    while pos <= totalLen do
        for j = 1, 16 do
            local idx = pos + (j - 1) * 4
            local b1, b2, b3, b4 = strbyte(padded, idx, idx + 3)
            W[j] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
        end

        for j = 17, 64 do
            local w15 = W[j - 15]
            local r7 = w15 % 128
            local rot7 = (w15 - r7) / 128 + r7 * 33554432
            local r18 = w15 % 262144
            local rot18 = (w15 - r18) / 262144 + r18 * 16384
            local sh3 = (w15 - (w15 % 8)) / 8
            local s0 = bxor3(rot7, rot18, sh3)

            local w2 = W[j - 2]
            local r17 = w2 % 131072
            local rot17 = (w2 - r17) / 131072 + r17 * 32768
            local r19 = w2 % 524288
            local rot19 = (w2 - r19) / 524288 + r19 * 8192
            local sh10 = (w2 - (w2 % 1024)) / 1024
            local s1 = bxor3(rot17, rot19, sh10)

            W[j] = (W[j - 16] + s0 + W[j - 7] + s1) % MOD32
        end

        local a, b, c, d = h1, h2, h3, h4
        local e, f, g, h = h5, h6, h7, h8

        for j = 1, 64 do
            local re6 = e % 64
            local rot6 = (e - re6) / 64 + re6 * 67108864
            local re11 = e % 2048
            local rot11 = (e - re11) / 2048 + re11 * 2097152
            local re25 = e % 33554432
            local rot25 = (e - re25) / 33554432 + re25 * 128
            local bigS1 = bxor3(rot6, rot11, rot25)

            local ch = ch32(e, f, g)
            local t1 = (h + bigS1 + ch + K_ROUND[j] + W[j]) % MOD32

            local ra2 = a % 4
            local rot2 = (a - ra2) / 4 + ra2 * 1073741824
            local ra13 = a % 8192
            local rot13 = (a - ra13) / 8192 + ra13 * 524288
            local ra22 = a % 4194304
            local rot22 = (a - ra22) / 4194304 + ra22 * 1024
            local bigS0 = bxor3(rot2, rot13, rot22)

            -- Algebraic bit-exact Maj(a, b, c) = (a + b + c - (a xor b xor c)) / 2
            local maj = (a + b + c - bxor3(a, b, c)) * 0.5
            local t2 = (bigS0 + maj) % MOD32

            h = g
            g = f
            f = e
            e = (d + t1) % MOD32
            d = c
            c = b
            b = a
            a = (t1 + t2) % MOD32
        end

        h1 = (h1 + a) % MOD32
        h2 = (h2 + b) % MOD32
        h3 = (h3 + c) % MOD32
        h4 = (h4 + d) % MOD32
        h5 = (h5 + e) % MOD32
        h6 = (h6 + f) % MOD32
        h7 = (h7 + g) % MOD32
        h8 = (h8 + h) % MOD32

        pos = pos + 64
    end

    return packU32(h1) .. packU32(h2) .. packU32(h3) .. packU32(h4)
        .. packU32(h5) .. packU32(h6) .. packU32(h7) .. packU32(h8)
end

function NS.SHA256(msg)
    local raw = NS.SHA256Bytes(msg)
    local out = {}
    for i = 1, 32 do
        out[i] = strformat("%02x", strbyte(raw, i))
    end
    return tblconcat(out)
end

-- ============================================================================
-- Strict Base64 Decoder & Hex Helpers
-- ============================================================================

local B64_MAP = {}
do
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, #alphabet do
        B64_MAP[strbyte(alphabet, i)] = i - 1
    end
end

local B64_PAD = strbyte("=")

function NS.Base64Decode(b64)
    if type(b64) ~= "string" then
        return nil, "invalid_base64_type"
    end
    local clean = b64:gsub("%s+", "")
    local len = #clean
    if len == 0 then
        return ""
    end
    if (len % 4) ~= 0 then
        return nil, "invalid_base64_length"
    end

    local out = {}
    local idx = 1
    while idx <= len do
        local c1, c2, c3, c4 = strbyte(clean, idx, idx + 3)
        local v1 = B64_MAP[c1]
        local v2 = B64_MAP[c2]
        if not v1 or not v2 then
            return nil, "invalid_base64_char"
        end

        local isLastQuantum = (idx + 3 == len)
        if c3 == B64_PAD then
            if (not isLastQuantum) or c4 ~= B64_PAD then
                return nil, "invalid_base64_padding"
            end
            if (v2 % 16) ~= 0 then
                return nil, "noncanonical_base64_padding"
            end
            local b1 = v1 * 4 + floor(v2 / 16)
            out[#out + 1] = strchar(b1)
        elseif c4 == B64_PAD then
            if not isLastQuantum then
                return nil, "invalid_base64_padding"
            end
            local v3 = B64_MAP[c3]
            if not v3 then
                return nil, "invalid_base64_char"
            end
            if (v3 % 4) ~= 0 then
                return nil, "noncanonical_base64_padding"
            end
            local n = v1 * 4096 + v2 * 64 + v3
            local b1 = floor(n / 1024)
            local b2 = floor((n % 1024) / 4)
            out[#out + 1] = strchar(b1, b2)
        else
            local v3 = B64_MAP[c3]
            local v4 = B64_MAP[c4]
            if not v3 or not v4 then
                return nil, "invalid_base64_char"
            end
            local n = ((v1 * 64 + v2) * 64 + v3) * 64 + v4
            local b3 = n % 256
            n = (n - b3) / 256
            local b2 = n % 256
            local b1 = (n - b2) / 256
            out[#out + 1] = strchar(b1, b2, b3)
        end
        idx = idx + 4
    end

    return tblconcat(out)
end

local function hexToBytes(hexStr)
    if type(hexStr) ~= "string" then
        return nil
    end
    local clean = hexStr:gsub("%s+", "")
    if (#clean % 2) ~= 0 or not clean:match("^[0-9a-fA-F]*$") then
        return nil
    end
    local out = {}
    local n = #clean
    for i = 1, n, 2 do
        local byteVal = tonumber(strsub(clean, i, i + 1), 16)
        if not byteVal then
            return nil
        end
        out[#out + 1] = strchar(byteVal)
    end
    return tblconcat(out)
end

-- ============================================================================
-- NIST SP 800-208 / RFC 8554 LMS_SHA256_M32_H10 + LMOTS_SHA256_N32_W4 Verifier
-- ============================================================================

local LMS_TYPE_SHA256_M32_H10 = 6      -- 0x00000006
local LMOTS_TYPE_SHA256_N32_W4 = 3     -- 0x00000003
local LMS_NUM_LEAVES = 1024            -- 2^10
local LMS_H = 10
local LMOTS_P = 67
local LMS_SIG_BYTES = 2508             -- 4 + 4 + 32 + 67*32 + 4 + 10*32

local D_PBLC = "\128\128"              -- 0x80 0x80
local D_MESG = "\129\129"              -- 0x81 0x81
local D_LEAF = "\130\130"              -- 0x82 0x82
local D_INTR = "\131\131"              -- 0x83 0x83

local function coefW4(binStr, idx)
    local b = strbyte(binStr, floor(idx / 2) + 1)
    if (idx % 2) == 0 then
        return floor(b / 16)
    end
    return b % 16
end

local function verifyLMSWithKeyHex(message, rawSigB64, pkHex)
    if type(pkHex) ~= "string" or #pkHex ~= 112 then
        return false, "invalid_pubkey"
    end

    local pkBytes = hexToBytes(pkHex)
    if not pkBytes or #pkBytes ~= 56 then
        return false, "invalid_pubkey_hex"
    end

    local pkLmsType = unpackU32(pkBytes, 1)
    local pkLmotsType = unpackU32(pkBytes, 5)
    if pkLmsType ~= LMS_TYPE_SHA256_M32_H10 then
        return false, "invalid_pubkey_lms_type"
    end
    if pkLmotsType ~= LMOTS_TYPE_SHA256_N32_W4 then
        return false, "invalid_pubkey_lmots_type"
    end

    local I = strsub(pkBytes, 9, 24)
    local root = strsub(pkBytes, 25, 56)

    local sigBytes, b64Err = NS.Base64Decode(rawSigB64)
    if not sigBytes then
        return false, b64Err or "invalid_base64"
    end
    if #sigBytes ~= LMS_SIG_BYTES then
        return false, "invalid_sig_length"
    end

    local q = unpackU32(sigBytes, 1)
    if not q or q < 0 or q >= LMS_NUM_LEAVES then
        return false, "invalid_q"
    end

    local sigLmotsType = unpackU32(sigBytes, 5)
    if sigLmotsType ~= LMOTS_TYPE_SHA256_N32_W4 then
        return false, "invalid_sig_lmots_type"
    end

    local sigLmsType = unpackU32(sigBytes, 2185)
    if sigLmsType ~= LMS_TYPE_SHA256_M32_H10 then
        return false, "invalid_sig_lms_type"
    end

    local C = strsub(sigBytes, 9, 40)
    local sha256Bytes = NS.SHA256Bytes

    -- Step A (RFC 8554 Section 4.6): Compute LMOTS candidate public key Kc
    local iq = I .. packU32(q)
    local Q = sha256Bytes(iq .. D_MESG .. C .. message)

    local ckSum = 0
    for i = 0, 63 do
        ckSum = ckSum + (15 - coefW4(Q, i))
    end
    local cksm = (ckSum * 16) % 65536
    local Q_ext = Q .. packU16(cksm)

    local kcParts = { iq, D_PBLC }
    for i = 0, LMOTS_P - 1 do
        local a = coefW4(Q_ext, i)
        local startPos = 41 + i * 32
        local tmp = strsub(sigBytes, startPos, startPos + 31)
        local iqI = iq .. packU16(i)
        for j = a, 14 do
            tmp = sha256Bytes(iqI .. strchar(j) .. tmp)
        end
        kcParts[#kcParts + 1] = tmp
    end
    local Kc = sha256Bytes(tblconcat(kcParts))

    -- Step B (RFC 8554 Section 5.4.2): Verify Merkle Authentication Path
    local nodeNum = LMS_NUM_LEAVES + q
    local tmp = sha256Bytes(I .. packU32(nodeNum) .. D_LEAF .. Kc)
    for lvl = 0, LMS_H - 1 do
        local pStart = 2189 + lvl * 32
        local sib = strsub(sigBytes, pStart, pStart + 31)
        local parentNum = floor(nodeNum / 2)
        if (nodeNum % 2) == 1 then
            tmp = sha256Bytes(I .. packU32(parentNum) .. D_INTR .. sib .. tmp)
        else
            tmp = sha256Bytes(I .. packU32(parentNum) .. D_INTR .. tmp .. sib)
        end
        nodeNum = parentNum
    end

    if tmp == root then
        return true, q
    end
    return false, "signature_mismatch"
end

function NS.LMSVerifySHA256(message, sigB64, pubKeyHexOverride)
    if type(message) ~= "string" then
        return false, "invalid_message"
    end
    if type(sigB64) ~= "string" or sigB64 == "" then
        return false, "missing_signature"
    end

    -- Optional multi-key rotation prefix: "k<id>:<base64>"
    local keyIdStr, strippedSig = sigB64:match("^[kK](%d+):(.+)$")
    local requestedKeyId = nil
    local rawSigB64 = sigB64
    if keyIdStr then
        requestedKeyId = tonumber(keyIdStr)
        rawSigB64 = strippedSig
        if not requestedKeyId or requestedKeyId < 1 then
            return false, "unknown_key_id"
        end
    end

    -- Explicit override (string key or table map of keyId -> pubKeyHex)
    if type(pubKeyHexOverride) == "table" then
        if requestedKeyId then
            local pk = pubKeyHexOverride[requestedKeyId]
            if type(pk) ~= "string" then
                return false, "unknown_key_id"
            end
            return verifyLMSWithKeyHex(message, rawSigB64, pk)
        end
        local candidates = {}
        local seen = {}
        local activeId = tonumber(NS.ACTIVE_PUBLIC_KEY_ID) or 1
        if type(pubKeyHexOverride[activeId]) == "string" then
            candidates[#candidates + 1] = pubKeyHexOverride[activeId]
            seen[pubKeyHexOverride[activeId]] = true
        end
        for _, pk in pairs(pubKeyHexOverride) do
            if type(pk) == "string" and not seen[pk] then
                candidates[#candidates + 1] = pk
                seen[pk] = true
            end
        end
        local lastErr = "invalid_pubkey"
        for i = 1, #candidates do
            local ok, res = verifyLMSWithKeyHex(message, rawSigB64, candidates[i])
            if ok then
                return true, res
            end
            lastErr = res
        end
        return false, lastErr
    elseif type(pubKeyHexOverride) == "string" then
        if requestedKeyId then
            local activeId = tonumber(NS.ACTIVE_PUBLIC_KEY_ID) or 1
            if requestedKeyId ~= activeId then
                return false, "unknown_key_id"
            end
        end
        return verifyLMSWithKeyHex(message, rawSigB64, pubKeyHexOverride)
    end

    -- Production multi-key rotation lookup from NS.SPOTLIGHT_PUBLIC_KEYS / NS.SPOTLIGHT_PUBLIC_KEY
    if requestedKeyId then
        local pk = (type(NS.GetSpotlightPublicKey) == "function" and NS.GetSpotlightPublicKey(requestedKeyId))
            or (type(NS.SPOTLIGHT_PUBLIC_KEYS) == "table" and NS.SPOTLIGHT_PUBLIC_KEYS[requestedKeyId])
            or nil
        if type(pk) ~= "string" then
            return false, "unknown_key_id"
        end
        return verifyLMSWithKeyHex(message, rawSigB64, pk)
    end

    -- Bare <b64>: try active key first, then every remaining key in NS.SPOTLIGHT_PUBLIC_KEYS
    local candidates = {}
    local seen = {}
    local function addCandidate(pk)
        if type(pk) == "string" and pk ~= "" and not seen[pk] then
            seen[pk] = true
            candidates[#candidates + 1] = pk
        end
    end

    local activeId = tonumber(NS.ACTIVE_PUBLIC_KEY_ID) or 1
    if type(NS.GetSpotlightPublicKey) == "function" then
        addCandidate(NS.GetSpotlightPublicKey(activeId))
    elseif type(NS.SPOTLIGHT_PUBLIC_KEYS) == "table" then
        addCandidate(NS.SPOTLIGHT_PUBLIC_KEYS[activeId])
    end
    if type(NS.SPOTLIGHT_PUBLIC_KEY) == "table" then
        addCandidate(NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex)
    end
    if type(NS.GetSpotlightPublicKeyIds) == "function" then
        local ids = NS.GetSpotlightPublicKeyIds()
        for i = 1, #ids do
            addCandidate(NS.GetSpotlightPublicKey(ids[i]))
        end
    end

    local lastErr = "invalid_pubkey"
    for i = 1, #candidates do
        local ok, res = verifyLMSWithKeyHex(message, rawSigB64, candidates[i])
        if ok then
            return true, res
        end
        lastErr = res
    end
    return false, lastErr
end

-- ============================================================================
-- Spotlight-Only Canonical NIST LMS Verifier
-- ============================================================================

function NS.VerifySignedSpotlight(shardKey, version, expires, entriesStr, sigB64, pubKeyHexOverride)
    if type(shardKey) ~= "string" or shardKey == "" then
        return false, "invalid_shard"
    end
    local verNum = tonumber(version)
    if not verNum or verNum <= 0 or floor(verNum) ~= verNum then
        return false, "invalid_version"
    end
    local expNum = tonumber(expires)
    if not expNum or expNum < 0 or floor(expNum) ~= expNum then
        return false, "invalid_expires"
    end
    if type(entriesStr) ~= "string" then
        return false, "invalid_entries"
    end
    if type(sigB64) ~= "string" or sigB64 == "" then
        return false, "missing_signature"
    end

    local canonical = tostring(shardKey):lower()
        .. "|" .. tostring(verNum)
        .. "|" .. tostring(expNum)
        .. "|" .. tostring(entriesStr)

    return NS.LMSVerifySHA256(canonical, sigB64, pubKeyHexOverride)
end

return NS
