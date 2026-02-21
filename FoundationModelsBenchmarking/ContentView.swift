//
//  ContentView.swift
//  FoundationModelsBenchmarking
//
//  Created by Michael Amore on 2/21/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = BenchmarkViewModel()
    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            RunListView(runs: viewModel.runs, selection: $viewModel.selectedRunID)
        } detail: {
            VStack(spacing: 0) {
                DetailHeaderView(viewModel: viewModel)
                Divider()
                    .opacity(0.2)
                if let run = viewModel.selectedRun {
                    RunDetailView(run: run, monitor: viewModel.monitor)
                } else {
                    DashboardView(viewModel: viewModel)
                }
            }
            .background(AppTheme.background)
        }
        .navigationSplitViewStyle(.balanced)
        .navigationSplitViewColumnWidth(min: 260, ideal: 320, max: 380)
        .tint(AppTheme.accent)
        .preferredColorScheme(.dark)
    }
}

#Preview {
    ContentView()
        .frame(width: 1200, height: 800)
}
