import Lake
open System Lake DSL

package «hex-arith» where
  leanOptions := #[⟨`doc.verso, true⟩, ⟨`doc.verso.suggestions, false⟩]


private def hexArithOTarget (pkg : Package) (src : String) : FetchM (Job FilePath) := do
  let stem := (src.dropEnd 2).toString
  let oFile := pkg.dir / defaultBuildDir / "HexArith" / "ffi" / s!"{stem}.o"
  let srcTarget ← inputTextFile <| pkg.dir / "HexArith" / "ffi" / src
  buildFileAfterDep oFile srcTarget fun srcFile => do
    -- `LEAN_EXPORTING` makes `LEAN_EXPORT` a dllexport on Windows, as Lake
    -- does for Lean's own C; a carrier DLL otherwise hides these symbols.
    let flags := #["-I", (← getLeanIncludeDir).toString, "-fPIC", "-O3",
      "-DLEAN_EXPORTING"]
    -- Mathlib's sandbox permits writes in the build directory, but not /tmp.
    -- Set TMPDIR for this compiler process only, including compiler wrappers.
    createParentDirs oFile
    proc {
      cmd := "cc"
      args := #["-c", "-o", oFile.toString, srcFile.toString] ++ flags
      env := #[("TMPDIR", some (← IO.FS.realPath (oFile.parent.getD ".")).toString)]
    }

target hexarithWideO pkg : FilePath := hexArithOTarget pkg "wide_arith.c"

target hexarithGcdO pkg : FilePath := hexArithOTarget pkg "extended_gcd.c"

@[default_target]
lean_lib HexArith where
  precompileModules := true

lean_lib HexArithNative where
  roots := #[`HexArithNative]
  globs := #[.one `HexArithNative, .one `HexArith.UInt64.Wide,
    .one `HexArith.Nat.ExtendedGcd]
  precompileModules := true
  moreLinkObjs := #[hexarithWideO, hexarithGcdO]
  -- TODO(lean4#15160): remove -lgmp with the local extended_gcd.c adapter.
  moreLinkArgs := #["-lgmp"]

lean_lib HexArithTests where
  globs := #[`HexArith.ExtendedGcdTests]
