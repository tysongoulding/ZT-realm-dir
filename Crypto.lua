local ADDON_NAME, NS = ...
if type(NS) ~= "table" then NS = {} end

-- Post-Quantum Crypto: FIPS 180-4 SHA-256 (WoW C bit fast-path + pure-Lua 5.1 fallback),
-- Strict RFC 4648 Base64 Decoder, and NIST SP 800-208 / RFC 8554 LMS_SHA256_M32_H10 Verifier.

local MOD32 = 4294967296
local floor, strbyte, strchar, strsub = math.floor, string.byte, string.char, string.sub
local strformat, tblconcat = string.format, table.concat

-- Detect WoW's native C `bit` library for 6x-10x faster SHA-256 / LMS verification.
local bitLib = type(_G) == "table" and _G.bit or nil
local HAS_BIT = type(bitLib) == "table"
    and type(bitLib.bxor) == "function" and type(bitLib.band) == "function"
    and type(bitLib.bor) == "function" and type(bitLib.bnot) == "function"
    and type(bitLib.rshift) == "function" and type(bitLib.lshift) == "function"

local XOR8, bxor3, ch32
if not HAS_BIT then
    XOR8 = {}
    for a = 0, 255 do XOR8[a] = {} end
    XOR8[0][0] = 0
    local step = 1
    while step < 256 do
        for a = 0, step - 1 do
            local rA, rA2 = XOR8[a], XOR8[a + step]
            for b = 0, step - 1 do
                local v = rA[b]
                rA[b + step], rA2[b], rA2[b + step] = v + step, v + step, v
            end
        end
        step = step * 2
    end

    bxor3 = function(x, y, z)
        local x0 = x % 256; local xr = (x - x0) / 256; local x1 = xr % 256; xr = (xr - x1) / 256; local x2 = xr % 256
        local y0 = y % 256; local yr = (y - y0) / 256; local y1 = yr % 256; yr = (yr - y1) / 256; local y2 = yr % 256
        local z0 = z % 256; local zr = (z - z0) / 256; local z1 = zr % 256; zr = (zr - z1) / 256; local z2 = zr % 256
        return XOR8[XOR8[x0][y0]][z0]
            + XOR8[XOR8[x1][y1]][z1] * 256
            + XOR8[XOR8[x2][y2]][z2] * 65536
            + XOR8[XOR8[(xr - x2) / 256][(yr - y2) / 256]][(zr - z2) / 256] * 16777216
    end

    ch32 = function(e, f, g)
        local e0 = e % 256; local er = (e - e0) / 256; local e1 = er % 256; er = (er - e1) / 256; local e2 = er % 256
        local f0 = f % 256; local fr = (f - f0) / 256; local f1 = fr % 256; fr = (fr - f1) / 256; local f2 = fr % 256
        local g0 = g % 256; local gr = (g - g0) / 256; local g1 = gr % 256; gr = (gr - g1) / 256; local g2 = gr % 256
        local diff = (XOR8[e0][g0] - XOR8[e0][f0])
            + (XOR8[e1][g1] - XOR8[e1][f1]) * 256
            + (XOR8[e2][g2] - XOR8[e2][f2]) * 65536
            + (XOR8[(er - e2) / 256][(gr - g2) / 256] - XOR8[(er - e2) / 256][(fr - f2) / 256]) * 16777216
        return (f + g + diff) * 0.5
    end
end

-- FIPS 180-4 initial hash values (first 8 primes) and round constants (first 64 primes).
local H_INIT, K_ROUND = {}, {}
do
    local primes, cand = {}, 2
    while #primes < 64 do
        local isP = true
        for i = 1, #primes do
            local p = primes[i]
            if p * p > cand then break end
            if cand % p == 0 then isP = false; break end
        end
        if isP then primes[#primes + 1] = cand end
        cand = cand + 1
    end
    for i = 1, 8 do H_INIT[i] = floor(((primes[i] ^ 0.5) % 1) * MOD32) end
    for i = 1, 64 do K_ROUND[i] = floor(((primes[i] ^ (1 / 3)) % 1) * MOD32) end
end

local function packU32(val)
    local v = floor(val) % MOD32
    local b4 = v % 256; v = (v - b4) / 256
    local b3 = v % 256; v = (v - b3) / 256
    local b2 = v % 256
    return strchar((v - b2) / 256, b2, b3, b4)
end

local function packU16(val)
    local v = floor(val) % 65536
    local b2 = v % 256
    return strchar((v - b2) / 256, b2)
end

local function unpackU32(s, off)
    local b1, b2, b3, b4 = strbyte(s, off, off + 3)
    return b4 and (((b1 * 256 + b2) * 256 + b3) * 256 + b4) or nil
end

local W = {}
local bxor, band, bor, bnot, rshift, lshift
if HAS_BIT then
    bxor, band, bor, bnot, rshift, lshift = bitLib.bxor, bitLib.band, bitLib.bor, bitLib.bnot, bitLib.rshift, bitLib.lshift
end

function NS.SHA256Bytes(msg)
    local data = tostring(msg or "")
    local origLen = #data
    local bitLen = origLen * 8
    local rem = (origLen + 1) % 64
    local padZeros = (rem <= 56) and (56 - rem) or (120 - rem)
    local padded = data .. "\128" .. string.rep("\0", padZeros)
        .. packU32(floor(bitLen / MOD32)) .. packU32(bitLen % MOD32)

    local h1, h2, h3, h4 = H_INIT[1], H_INIT[2], H_INIT[3], H_INIT[4]
    local h5, h6, h7, h8 = H_INIT[5], H_INIT[6], H_INIT[7], H_INIT[8]

    for pos = 1, #padded, 64 do
        for j = 1, 16 do
            local b1, b2, b3, b4 = strbyte(padded, pos + (j - 1) * 4, pos + j * 4 - 1)
            W[j] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
        end
        if HAS_BIT then
            for j = 17, 64 do
                local w15, w2 = W[j - 15], W[j - 2]
                local s0 = bxor(bxor(bor(rshift(w15, 7), lshift(w15, 25)), bor(rshift(w15, 18), lshift(w15, 14))), rshift(w15, 3))
                local s1 = bxor(bxor(bor(rshift(w2, 17), lshift(w2, 15)), bor(rshift(w2, 19), lshift(w2, 13))), rshift(w2, 10))
                W[j] = (W[j - 16] + s0 + W[j - 7] + s1) % MOD32
            end
            local a, b, c, d, e, f, g, h = h1, h2, h3, h4, h5, h6, h7, h8
            for j = 1, 64 do
                local S1 = bxor(bxor(bor(rshift(e, 6), lshift(e, 26)), bor(rshift(e, 11), lshift(e, 21))), bor(rshift(e, 25), lshift(e, 7)))
                local ch = bxor(band(e, f), band(bnot(e), g))
                local t1 = (h + S1 + ch + K_ROUND[j] + W[j]) % MOD32
                local S0 = bxor(bxor(bor(rshift(a, 2), lshift(a, 30)), bor(rshift(a, 13), lshift(a, 19))), bor(rshift(a, 22), lshift(a, 10)))
                local maj = bor(bor(band(a, b), band(a, c)), band(b, c))
                local t2 = (S0 + maj) % MOD32
                h, g, f, e = g, f, e, (d + t1) % MOD32
                d, c, b, a = c, b, a, (t1 + t2) % MOD32
            end
            h1, h2, h3, h4 = (h1 + a) % MOD32, (h2 + b) % MOD32, (h3 + c) % MOD32, (h4 + d) % MOD32
            h5, h6, h7, h8 = (h5 + e) % MOD32, (h6 + f) % MOD32, (h7 + g) % MOD32, (h8 + h) % MOD32
        else
            for j = 17, 64 do
                local w15, w2 = W[j - 15], W[j - 2]
                local r7, r18 = w15 % 128, w15 % 262144
                local s0 = bxor3((w15 - r7) / 128 + r7 * 33554432, (w15 - r18) / 262144 + r18 * 16384, (w15 - w15 % 8) / 8)
                local r17, r19 = w2 % 131072, w2 % 524288
                local s1 = bxor3((w2 - r17) / 131072 + r17 * 32768, (w2 - r19) / 524288 + r19 * 8192, (w2 - w2 % 1024) / 1024)
                W[j] = (W[j - 16] + s0 + W[j - 7] + s1) % MOD32
            end
            local a, b, c, d, e, f, g, h = h1, h2, h3, h4, h5, h6, h7, h8
            for j = 1, 64 do
                local re6, re11, re25 = e % 64, e % 2048, e % 33554432
                local S1 = bxor3((e - re6) / 64 + re6 * 67108864, (e - re11) / 2048 + re11 * 2097152, (e - re25) / 33554432 + re25 * 128)
                local t1 = (h + S1 + ch32(e, f, g) + K_ROUND[j] + W[j]) % MOD32
                local ra2, ra13, ra22 = a % 4, a % 8192, a % 4194304
                local S0 = bxor3((a - ra2) / 4 + ra2 * 1073741824, (a - ra13) / 8192 + ra13 * 524288, (a - ra22) / 4194304 + ra22 * 1024)
                local t2 = (S0 + (a + b + c - bxor3(a, b, c)) * 0.5) % MOD32
                h, g, f, e = g, f, e, (d + t1) % MOD32
                d, c, b, a = c, b, a, (t1 + t2) % MOD32
            end
            h1, h2, h3, h4 = (h1 + a) % MOD32, (h2 + b) % MOD32, (h3 + c) % MOD32, (h4 + d) % MOD32
            h5, h6, h7, h8 = (h5 + e) % MOD32, (h6 + f) % MOD32, (h7 + g) % MOD32, (h8 + h) % MOD32
        end
    end

    return packU32(h1) .. packU32(h2) .. packU32(h3) .. packU32(h4)
        .. packU32(h5) .. packU32(h6) .. packU32(h7) .. packU32(h8)
end

function NS.SHA256(msg)
    local raw, out = NS.SHA256Bytes(msg), {}
    for i = 1, 32 do out[i] = strformat("%02x", strbyte(raw, i)) end
    return tblconcat(out)
end

-- Strict RFC 4648 Base64 Decoder & Hex Helper
local B64_MAP, B64_PAD = {}, strbyte("=")
do
    local alpha = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, #alpha do B64_MAP[strbyte(alpha, i)] = i - 1 end
end

function NS.Base64Decode(b64)
    if type(b64) ~= "string" then return nil, "invalid_base64_type" end
    local clean = b64:gsub("%s+", "")
    local len = #clean
    if len == 0 then return "" end
    if (len % 4) ~= 0 then return nil, "invalid_base64_length" end

    local out = {}
    for idx = 1, len, 4 do
        local c1, c2, c3, c4 = strbyte(clean, idx, idx + 3)
        local v1, v2, isLast = B64_MAP[c1], B64_MAP[c2], (idx + 3 == len)
        if not v1 or not v2 then return nil, "invalid_base64_char" end
        if c3 == B64_PAD then
            if (not isLast) or c4 ~= B64_PAD then return nil, "invalid_base64_padding" end
            if (v2 % 16) ~= 0 then return nil, "noncanonical_base64_padding" end
            out[#out + 1] = strchar(v1 * 4 + floor(v2 / 16))
        elseif c4 == B64_PAD then
            if not isLast then return nil, "invalid_base64_padding" end
            local v3 = B64_MAP[c3]
            if not v3 then return nil, "invalid_base64_char" end
            if (v3 % 4) ~= 0 then return nil, "noncanonical_base64_padding" end
            local n = v1 * 4096 + v2 * 64 + v3
            out[#out + 1] = strchar(floor(n / 1024), floor((n % 1024) / 4))
        else
            local v3, v4 = B64_MAP[c3], B64_MAP[c4]
            if not v3 or not v4 then return nil, "invalid_base64_char" end
            local n = ((v1 * 64 + v2) * 64 + v3) * 64 + v4
            local b3 = n % 256; n = (n - b3) / 256; local b2 = n % 256
            out[#out + 1] = strchar((n - b2) / 256, b2, b3)
        end
    end
    return tblconcat(out)
end

local function hexToBytes(hexStr)
    if type(hexStr) ~= "string" then return nil end
    local clean = hexStr:gsub("%s+", "")
    if (#clean % 2) ~= 0 or not clean:match("^[0-9a-fA-F]*$") then return nil end
    local out = {}
    for i = 1, #clean, 2 do
        local b = tonumber(strsub(clean, i, i + 1), 16)
        if not b then return nil end
        out[#out + 1] = strchar(b)
    end
    return tblconcat(out)
end

-- NIST SP 800-208 / RFC 8554 LMS_SHA256_M32_H10 + LMOTS_SHA256_N32_W4 Verifier
local LMS_TYPE_H10, LMOTS_TYPE_W4, LMS_NUM_LEAVES, LMS_H, LMOTS_P, LMS_SIG_BYTES = 6, 3, 1024, 10, 67, 2508
local D_PBLC, D_MESG, D_LEAF, D_INTR = "\128\128", "\129\129", "\130\130", "\131\131"

local function coefW4(binStr, idx)
    local b = strbyte(binStr, floor(idx / 2) + 1)
    return ((idx % 2) == 0) and floor(b / 16) or (b % 16)
end

local function verifyLMSWithKeyHex(message, rawSigB64, pkHex)
    if type(pkHex) ~= "string" or #pkHex ~= 112 then return false, "invalid_pubkey" end
    local pkBytes = hexToBytes(pkHex)
    if not pkBytes or #pkBytes ~= 56 then return false, "invalid_pubkey_hex" end
    if unpackU32(pkBytes, 1) ~= LMS_TYPE_H10 then return false, "invalid_pubkey_lms_type" end
    if unpackU32(pkBytes, 5) ~= LMOTS_TYPE_W4 then return false, "invalid_pubkey_lmots_type" end

    local sigBytes, b64Err = NS.Base64Decode(rawSigB64)
    if not sigBytes then return false, b64Err or "invalid_base64" end
    if #sigBytes ~= LMS_SIG_BYTES then return false, "invalid_sig_length" end
    local q = unpackU32(sigBytes, 1)
    if not q or q < 0 or q >= LMS_NUM_LEAVES then return false, "invalid_q" end
    if unpackU32(sigBytes, 5) ~= LMOTS_TYPE_W4 then return false, "invalid_sig_lmots_type" end
    if unpackU32(sigBytes, 2185) ~= LMS_TYPE_H10 then return false, "invalid_sig_lms_type" end

    local I, root, sha256Bytes = strsub(pkBytes, 9, 24), strsub(pkBytes, 25, 56), NS.SHA256Bytes
    local iq = I .. packU32(q)
    local Q = sha256Bytes(iq .. D_MESG .. strsub(sigBytes, 9, 40) .. message)
    local ckSum = 0
    for i = 0, 63 do ckSum = ckSum + (15 - coefW4(Q, i)) end
    local Q_ext, kcParts = Q .. packU16((ckSum * 16) % 65536), { iq, D_PBLC }
    for i = 0, LMOTS_P - 1 do
        local startPos, iqI = 41 + i * 32, iq .. packU16(i)
        local tmp = strsub(sigBytes, startPos, startPos + 31)
        for j = coefW4(Q_ext, i), 14 do tmp = sha256Bytes(iqI .. strchar(j) .. tmp) end
        kcParts[#kcParts + 1] = tmp
    end

    local nodeNum = LMS_NUM_LEAVES + q
    local tmp = sha256Bytes(I .. packU32(nodeNum) .. D_LEAF .. sha256Bytes(tblconcat(kcParts)))
    for lvl = 0, LMS_H - 1 do
        local pStart, parentNum = 2189 + lvl * 32, floor(nodeNum / 2)
        local sib = strsub(sigBytes, pStart, pStart + 31)
        local pair = ((nodeNum % 2) == 1) and (sib .. tmp) or (tmp .. sib)
        tmp, nodeNum = sha256Bytes(I .. packU32(parentNum) .. D_INTR .. pair), parentNum
    end
    if tmp == root then return true, q end
    return false, "signature_mismatch"
end

function NS.LMSVerifySHA256(message, sigB64, pubKeyHexOverride)
    if type(message) ~= "string" then return false, "invalid_message" end
    if type(sigB64) ~= "string" or sigB64 == "" then return false, "missing_signature" end

    local keyIdStr, strippedSig = sigB64:match("^[kK](%d+):(.+)$")
    local reqKeyId, rawSigB64 = keyIdStr and tonumber(keyIdStr) or nil, strippedSig or sigB64
    if keyIdStr and (not reqKeyId or reqKeyId < 1) then return false, "unknown_key_id" end

    local activeId = tonumber(NS.ACTIVE_PUBLIC_KEY_ID) or 1
    if type(pubKeyHexOverride) == "string" then
        if reqKeyId and reqKeyId ~= activeId then return false, "unknown_key_id" end
        return verifyLMSWithKeyHex(message, rawSigB64, pubKeyHexOverride)
    end

    local keyMap = type(pubKeyHexOverride) == "table" and pubKeyHexOverride or nil
    if reqKeyId then
        local pk = keyMap and keyMap[reqKeyId]
            or (not keyMap and ((NS.GetSpotlightPublicKey and NS.GetSpotlightPublicKey(reqKeyId))
            or (type(NS.SPOTLIGHT_PUBLIC_KEYS) == "table" and NS.SPOTLIGHT_PUBLIC_KEYS[reqKeyId])))
        if type(pk) ~= "string" then return false, "unknown_key_id" end
        return verifyLMSWithKeyHex(message, rawSigB64, pk)
    end

    local candidates, seen = {}, {}
    local function add(pk)
        if type(pk) == "string" and pk ~= "" and not seen[pk] then
            seen[pk] = true; candidates[#candidates + 1] = pk
        end
    end
    if keyMap then
        add(keyMap[activeId])
        for _, pk in pairs(keyMap) do add(pk) end
    else
        add(NS.GetSpotlightPublicKey and NS.GetSpotlightPublicKey(activeId) or (type(NS.SPOTLIGHT_PUBLIC_KEYS) == "table" and NS.SPOTLIGHT_PUBLIC_KEYS[activeId]))
        if type(NS.SPOTLIGHT_PUBLIC_KEY) == "table" then add(NS.SPOTLIGHT_PUBLIC_KEY.publicKeyHex) end
        if NS.GetSpotlightPublicKeyIds then
            for _, id in ipairs(NS.GetSpotlightPublicKeyIds()) do add(NS.GetSpotlightPublicKey(id)) end
        end
    end

    local lastErr = "invalid_pubkey"
    for i = 1, #candidates do
        local ok, res = verifyLMSWithKeyHex(message, rawSigB64, candidates[i])
        if ok then return true, res end
        lastErr = res
    end
    return false, lastErr
end

function NS.VerifySignedSpotlight(shardKey, version, expires, entriesStr, sigB64, pubKeyHexOverride)
    if type(shardKey) ~= "string" or shardKey == "" then return false, "invalid_shard" end
    local verNum, expNum = tonumber(version), tonumber(expires)
    if not verNum or verNum <= 0 or floor(verNum) ~= verNum then return false, "invalid_version" end
    if not expNum or expNum < 0 or floor(expNum) ~= expNum then return false, "invalid_expires" end
    if type(entriesStr) ~= "string" then return false, "invalid_entries" end
    if type(sigB64) ~= "string" or sigB64 == "" then return false, "missing_signature" end
    return NS.LMSVerifySHA256(shardKey:lower() .. "|" .. verNum .. "|" .. expNum .. "|" .. entriesStr, sigB64, pubKeyHexOverride)
end

return NS
