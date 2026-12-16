$ErrorActionPreference = "Stop"
$root = (Resolve-Path "$PSScriptRoot\..\..\..").Path
if (!(Test-Path "$root\lua54.dll")) {
  $root = @("FreeKill-release崭新出品","FreeKill-release") | ForEach-Object { Join-Path $root $_ } | Where-Object { Test-Path "$_\lua54.dll" } | Select-Object -First 1
}
$env:PATH="$root;$env:PATH"
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class TsLua {
 [DllImport("lua54.dll")] public static extern IntPtr luaL_newstate();
 [DllImport("lua54.dll")] public static extern void luaL_openlibs(IntPtr l);
 [DllImport("lua54.dll")] public static extern int luaL_loadstring(IntPtr l, string code);
 [DllImport("lua54.dll")] public static extern int lua_pcallk(IntPtr l,int a,int b,int c,IntPtr d,IntPtr e);
 [DllImport("lua54.dll")] public static extern IntPtr lua_tolstring(IntPtr l,int i,IntPtr len);
 [DllImport("lua54.dll")] public static extern void lua_close(IntPtr l);
}
"@
$l=[TsLua]::luaL_newstate()
$old=[Environment]::CurrentDirectory
try {
  [TsLua]::luaL_openlibs($l)
  [Environment]::CurrentDirectory=$root
  $status=[TsLua]::luaL_loadstring($l,'json=dofile("lua/lib/json.lua"); dofile("packages/ts_sanjun/tests/check.lua")')
  if (!$status) { $status=[TsLua]::lua_pcallk($l,0,0,0,0,0) }
  if ($status) { throw [Runtime.InteropServices.Marshal]::PtrToStringUTF8([TsLua]::lua_tolstring($l,-1,0)) }
  Write-Output "PASS"
} finally {
  [TsLua]::lua_close($l)
  [Environment]::CurrentDirectory=$old
}
