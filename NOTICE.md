# Notice

This repository is a packaging of two open-source projects by Laravel Holdings Inc.
Both are licensed under the MIT License, and both are used unmodified except for
the changes listed under "What we changed" in the README.

| Project | Repository | Version used | License |
|---|---|---|---|
| Laravel Rust application skeleton | https://github.com/laravel/rust | Tag `v0.3.0`, commit `fbfe5334914f8dcb3808d6ca4233a80dc5bbc2a2` (2026-12-08) | MIT |
| Laravel Rust framework | https://github.com/laravel/rust-framework | Tag `v0.3.0`, crate `laravel-rust` `0.3.0` on crates.io (2026-12-08) | MIT |

The framework is compiled into the application through the `laravel-rust`
requirement in `Cargo.toml`, together with its dependencies, which carry their
own licenses. `Cargo.lock` records the exact version of every dependency.

## License

Copyright (c) Laravel Holdings Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.

## Base images

The Dockerfile builds on these images, pinned by digest:

- `node:24.24-alpine3.24` (Node.js is MIT licensed; the Alpine Linux base is MIT licensed)
- `rust:1.100.1-alpine3.24` (Rust is MIT and Apache-2.0 licensed; the Alpine Linux base is MIT licensed)
- `alpine:3.24.4` (MIT licensed)

This packaging, the `entrypoint.sh`, the Dockerfile, and the documentation are
released under the MIT License as well.
