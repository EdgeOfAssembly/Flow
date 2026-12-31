<p align="center">
  <img src="assets/flow-logo.jpg" alt="Flow logo: Hard things become easy. Impossible things possible." width="320">
</p>

<p align="center">
  <a href="https://github.com/EdgeOfAssembly/Flow/releases/tag/v1.0.0">Download flowc 1.0.0</a>
  &nbsp;·&nbsp;
  <a href="spec/flow-language-v1.0.pdf">Language spec</a>
  &nbsp;·&nbsp;
  <a href="examples/">Examples</a>
</p>

# Flow

Flow is a compact, statically typed programming language. `flowc` is its
reference compiler for x86_64 Linux.

## A taste of Flow

```text
# Quicksort with lambdas and pipes
fn quicksort(xs: list[i64]) -> list[i64] begin
    if len(xs) <= 1 begin
        return xs
    end
    let pivot = xs[0]
    let rest = xs[1..]
    let left = rest |> filter(|x| x < pivot)
    let right = rest |> filter(|x| x >= pivot)
    quicksort(left) + [pivot] + quicksort(right)
end

fn main() begin
    let sorted = quicksort([3, 6, 8, 10, 1, 2, 1])
    print(sorted)                          # [1, 1, 2, 3, 6, 8, 10]
    print(sorted |> map(|x| x * 1_000))    # [1000, 1000, 2000, ...]
end
```

## Specification

- [Flow Language](spec/flow-language-v1.0.pdf)
- [Flow Standard Library](spec/flow-stdlib-v1.0.pdf)
- [Flow C-backend Implementation](spec/flow-c-backend-v1.0.pdf)

## Getting started

Download `flowc-1.0.0-x86_64-linux-musl-static.tar.zst` from the
[Flow 1.0.0 release](https://github.com/EdgeOfAssembly/Flow/releases/tag/v1.0.0)
and verify it with the release's `SHA256SUMS` file. The package contains the
fully statically linked `flowc` compiler for x86_64 Linux, which also produces
static executables. Extract it (GNU tar needs `zstd` installed) and put its `bin/` directory on your `PATH`.
Point `FLOWC_STDLIB` at this repository's `stdlib/` directory so imports resolve.

```sh
tar --zstd -xf flowc-1.0.0-x86_64-linux-musl-static.tar.zst
export PATH="$PWD/flowc-1.0.0-x86_64-linux-musl-static/bin:$PATH"
export FLOWC_STDLIB="$PWD/stdlib"
flowc -o hello examples/hello.flow
./hello
```

## Layout

| Directory | Contents |
|---|---|
| `spec/` | The three specification volumes |
| `examples/` | Example Flow programs |
| `stdlib/` | Standard library modules |
| `tests/conformance/` | Specification conformance tests |

## Tests

```sh
tests/conformance/run_conformance.sh
```

The runner needs `flowc` and a C compiler with `-std=c23` support. Override
them with `FLOWC=` and `CC=`.

Known limitations are listed in the appendices of the specification PDFs.

## TinyCC and relinking

`flowc` statically links TinyCC (`libtcc`), which is licensed under the
GNU Lesser General Public License version 2.1 or later.
The corresponding source of the modified TinyCC fork (`flow-tcc`, commit
`68b5ccaf42ff49148a40727c45a1951015e64c45`) is available in the same release as
[`tinycc-flow-tcc-68b5ccaf.tar.gz`](https://github.com/EdgeOfAssembly/Flow/releases/download/v1.0.0/tinycc-flow-tcc-68b5ccaf.tar.gz).
The compiler package includes a `relink/` directory containing the compiler's
object files and `relink.sh`, so you can rebuild TinyCC and relink `flowc`
against your version of it.

## License

Flow, by **EdgeOfAssembly**, is dual-licensed. Everyone may use Flow and
`flowc` free of charge, and programs you write in Flow are yours to license as
you like. Companies can purchase a commercial license for additional terms by
contacting EdgeOfAssembly at [haxbox2000@gmail.com](mailto:haxbox2000@gmail.com).
Flow itself is not licensed under the GPL; included third-party components
retain their own licenses. See [LICENSE](LICENSE).
