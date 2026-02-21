# Foundation Models Benchmarking

A macOS app to benchmark Apple Foundation Models on your Mac. It runs a predefined prompt suite using the Foundation Models framework, records response timing and throughput, captures system resource samples during the run, and stores results so you can compare performance over time.

## Features
- One-click benchmark suite
- Live Activity Monitor-like charts for CPU and memory while tests run
- System configuration snapshot per run (chip, cores, memory, OS, GPU)
- Run history with drill-in details per test
- JSON persistence in Application Support

## Requirements
- macOS 26 or later with Apple Intelligence enabled
- Xcode 26.2 or later

## Notes
- Token throughput is estimated from character counts (approx. 4 chars per token) for now.
- Edit the suite in `FoundationModelsBenchmarking/Models/BenchmarkModels.swift` to add or adjust tests.
