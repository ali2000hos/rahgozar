-- Cloudflare WARP as a plain Xray WireGuard node: register, find a working endpoint.
-- Protocol values follow github.com/bepass-org/warp-plus (warp/api.go, warp/endpoint.go).
local api = require "luci.passwall2.api"
local jsonc = require "luci.jsonc"
local util = require "luci.util"
local sys = require "luci.sys"
local fs = api.fs

local M = {}

local prefixes = { "162.159.192.", "162.159.195.", "188.114.96.", "188.114.97.", "188.114.98.", "188.114.99." }
local ports = { 500, 854, 859, 864, 878, 880, 890, 891, 894, 903, 908, 928, 934, 939, 942, 943, 945, 946, 955, 968,
	987, 988, 1002, 1010, 1014, 1018, 1070, 1074, 1180, 1387, 1701, 1843, 2371, 2408, 2506, 3138, 3476, 3581,
	3854, 4177, 4198, 4233, 4500, 5279, 5956, 7103, 7152, 7156, 7281, 7559, 8319, 8742, 8854, 8886 }

-- junk packets ahead of the handshake, so it is not the first thing a filter sees
M.finalmask = { udp = { { type = "noise", settings = { reset = 0, noise = {
	{ rand = "40-100", delay = "5-10" }, { rand = "40-100", delay = "5-10" }, { rand = "40-100", delay = "5-10" }
} } } } }

-- Returns the account fields a node needs, or nil when the answer is not a registration.
function M.parse_registration(body)
	local data = jsonc.parse(body or "")
	local config = data and data.config
	local peer = config and config.peers and config.peers[1]
	local address = config and config.interface and config.interface.addresses
	if not (peer and peer.public_key and address and address.v4 and config.client_id) then return nil end
	local reg = { public_key = peer.public_key, client_id = config.client_id, addresses = { address.v4 .. "/32" } }
	if address.v6 then reg.addresses[2] = address.v6 .. "/128" end
	return reg
end

local function register(public_key)
	local body = jsonc.stringify({ install_id = "", fcm_token = "", tos = os.date("!%Y-%m-%dT%H:%M:%S.000Z"),
		key = public_key, type = "Android", model = "PC", locale = "en_US", warp_enabled = true })
	-- when the name is blocked, the same API answers on other Cloudflare addresses
	for _, resolve in ipairs({ "", "--resolve api.cloudflareclient.com:443:141.101.113." .. math.random(1, 254) }) do
		local answer = sys.exec("curl -s --tlsv1.2 --tls-max 1.2 --connect-timeout 5 -m 8 " .. resolve ..
			" -H 'Content-Type: application/json; charset=UTF-8' -H 'User-Agent: okhttp/3.12.1'" ..
			" -H 'CF-Client-Version: a-6.30-3596' --data-binary " .. util.shellquote(body) ..
			" https://api.cloudflareclient.com/v0a4005/reg")
		local reg = M.parse_registration(answer)
		if reg then return reg end
	end
end

function M.random_endpoints(count)
	local list = {}
	for i = 1, count do
		list[i] = { address = prefixes[math.random(#prefixes)] .. math.random(1, 254), port = ports[math.random(#ports)] }
	end
	return list
end

-- not api.base64Decode: it drops zero bytes, and a client id may hold one
function M.reserved(client_id)
	local bytes, raw = {}, require("nixio").bin.b64decode(client_id) or ""
	for i = 1, #raw do bytes[i] = raw:byte(i) end
	return bytes
end

-- The same outbound the node will use, so a candidate gets the real handshake and noise.
function M.scan_config(reg, secret_key, endpoint, port)
	local reserved = M.reserved(reg.client_id)
	return { log = { loglevel = "none" },
		inbounds = { { listen = "127.0.0.1", port = port, protocol = "socks" } },
		outbounds = { { protocol = "wireguard",
			settings = { secretKey = secret_key, address = reg.addresses, mtu = 1280, reserved = reserved, noKernelTun = true,
				peers = { { publicKey = reg.public_key, endpoint = endpoint.address .. ":" .. endpoint.port } } },
			streamSettings = { finalmask = M.finalmask, sockopt = { mark = 255 } } } } }
end

-- Returns the first endpoint that carries a request, and its time in ms.
-- One at a time: two WireGuard outbounds in one Xray did not both pass traffic, and routers are small.
function M.scan(xray, reg, secret_key, endpoints)
	local port = api.get_new_port(48700, "tcp")
	local path = os.tmpname()
	local found, ms
	for _, endpoint in ipairs(endpoints) do
		fs.writefile(path, jsonc.stringify(M.scan_config(reg, secret_key, endpoint, port)))
		-- one shell owns the process from start to kill; a dead peer can stall a graceful exit, hence -9.
		-- The sleep lets a slow router open the SOCKS port. Any HTTP answer means the tunnel works.
		local code, seconds = sys.exec(util.shellquote(xray) .. " run -format json < " .. util.shellquote(path) ..
			" >/dev/null 2>&1 & pid=$!; sleep 2; curl -x socks5h://127.0.0.1:" .. port ..
			" -s -m 4 -o /dev/null -w '%{http_code} %{time_total}' http://1.1.1.1/; kill -9 $pid; wait $pid 2>/dev/null"
		):match("(%d+) ([%d%.]+)")
		if code and code ~= "000" then
			found, ms = endpoint, math.floor(tonumber(seconds) * 1000 + 0.5)
			break
		end
	end
	fs.remove(path)
	return found, ms
end

function M.node_values(reg, secret_key, endpoint)
	return {
		type = "Xray", protocol = "wireguard", remarks = "WARP", add_mode = "1",
		address = endpoint.address, port = tostring(endpoint.port),
		wireguard_secret_key = secret_key, wireguard_public_key = reg.public_key,
		wireguard_local_address = reg.addresses, wireguard_reserved = table.concat(M.reserved(reg.client_id), ","),
		wireguard_mtu = "1280", wireguard_keepAlive = "25",
		use_finalmask = "1", finalmask = api.base64Encode(jsonc.stringify(M.finalmask))
	}
end

-- shortcut: a failed scan drops the new account and a retry registers another; keep it for rescans if
-- Cloudflare starts limiting registrations.
-- Returns the node's uci values and the latency, or nil and "xray", "register" or "scan".
function M.create()
	local xray = api.finded_com("xray")
	if not xray then return nil, "xray" end
	math.randomseed(os.time() + require("nixio").getpid())
	local key = api.gen_wireguard_key()
	local reg = key and register(key.public_key)
	if not reg then return nil, "register" end
	local endpoint, ms = M.scan(xray, reg, key.private_key, M.random_endpoints(5))
	if not endpoint then return nil, "scan" end
	return M.node_values(reg, key.private_key, endpoint), ms
end

return M
