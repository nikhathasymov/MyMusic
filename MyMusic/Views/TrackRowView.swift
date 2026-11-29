//
//  TrackRowView.swift
//  MyMusic
//
//  Created by Nikhat on 5/10/26.
//

import SwiftUI

struct TrackRowView: View {
    let track: AudioTrack
    
    var body: some View {
        HStack {
            // Artwork logic
            if let data = track.artworkData, let img = UIImage(data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 50, height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(.gray.opacity(0.2))
                    .frame(width: 50, height: 50)
                    .overlay(Image(systemName: "music.note"))
            }
            
            VStack(alignment: .leading) {
                Text(track.displayName)
                    .font(.headline)
                Text(track.artist ?? "Unknown Artist")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
