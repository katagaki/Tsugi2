//
//  MoreLicensesView.swift
//  Buses
//
//  Created by 堅書 on 2023/06/09.
//

import SwiftUI

struct MoreLicensesView: View {

    var body: some View {
        List {
            ForEach(Dependency.all) { dependency in
                Section {
                    Text(dependency.licenseText)
                        .font(.caption)
                        .monospaced()
                        .listRowBackground(Color.clear)
                } header: {
                    Text(dependency.name)
                }
            }
        }
        .listStyle(.grouped)
        .navigationTitle("More.Attributions")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct Dependency: Identifiable {
    let id: String
    let name: String
    let licenseText: String

    init(name: String, licenseText: String) {
        self.id = name
        self.name = name
        self.licenseText = licenseText
    }

    static let all: [Dependency] = [
        Dependency(
            name: "LTA DataMall",
            licenseText: """
            This app uses data from LTA DataMall. For more information, visit https://datamall.lta.gov.sg.
            """
        ),
        Dependency(
            name: "BusRouter SG",
            licenseText: """
            This app uses data graciously provided by BusRouter SG. For more information, visit https://github.com/cheeaun/sgbusdata.
            """
        ),
        Dependency(
            name: "Singapore Rail Data",
            licenseText: """
            This app uses MRT and LRT station and line data from cheeaun/sgraildata. For more information, visit https://github.com/cheeaun/sgraildata.
            """
        ),
        Dependency(
            name: "data.gov.sg",
            licenseText: """
            Contains information from the Fare Structure for MRTs and LRTs dataset accessed from data.gov.sg, which is made available under the terms of the Singapore Open Data Licence version 1.0 (https://data.gov.sg/open-data-licence).
            """
        ),
        Dependency(
            name: "Polyline",
            licenseText: """
            The MIT License (MIT)

            Copyright (c) 2015 Raphaël Mor

            Permission is hereby granted, free of charge, to any person obtaining a copy \
            of this software and associated documentation files (the "Software"), to deal \
            in the Software without restriction, including without limitation the rights \
            to use, copy, modify, merge, publish, distribute, sublicense, and/or sell \
            copies of the Software, and to permit persons to whom the Software is \
            furnished to do so, subject to the following conditions:

            The above copyright notice and this permission notice shall be included in all \
            copies or substantial portions of the Software.

            THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
            IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, \
            FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE \
            AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER \
            LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
            OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE \
            SOFTWARE.
            """
        ),
        Dependency(
            name: "VariableBlurView",
            licenseText: """
            MIT License

            Copyright (c) 2023 A. Zheng

            Permission is hereby granted, free of charge, to any person obtaining a copy \
            of this software and associated documentation files (the "Software"), to deal \
            in the Software without restriction, including without limitation the rights \
            to use, copy, modify, merge, publish, distribute, sublicense, and/or sell \
            copies of the Software, and to permit persons to whom the Software is \
            furnished to do so, subject to the following conditions:

            The above copyright notice and this permission notice shall be included in all \
            copies or substantial portions of the Software.

            THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
            IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, \
            FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE \
            AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER \
            LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
            OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE \
            SOFTWARE.
            """
        )
    ]
}
