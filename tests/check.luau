-- Tiny test runner.
local process = require("@lune/process")
local T = { passed = 0, failed = 0 }
function T.test(name, f)
	local ok, err = xpcall(f, function(e)
		return tostring(e) .. "\n" .. debug.traceback()
	end)
	if ok then
		T.passed += 1
		print("  ok    " .. name)
	else
		T.failed += 1
		print("  FAIL  " .. name .. "\n        " .. err)
	end
end
function T.eq(a, b, note)
	if a ~= b then
		error(`{note or "values differ"}: got {a}, expected {b}`, 2)
	end
end
function T.finish()
	print(`{T.passed} passed, {T.failed} failed`)
	if T.failed > 0 then
		process.exit(1)
	end
end
return T
