/// The tracks being played and the order they play in.
/// It knows nothing about audio, so its rules are easy to test on their own.
struct PlayQueue<Item: Equatable> {
    private var items: [Item] = []   // the order shown in the library
    private var order: [Item] = []   // the order they play in
    private var position = 0         // where we are in `order`
    private(set) var isShuffled = false

    var current: Item? {
        order.indices.contains(position) ? order[position] : nil
    }

    /// Every track in the order it will play.
    var ordered: [Item] { order }

    /// Jumps to a track that is already in the queue, keeping the order.
    mutating func jump(to item: Item) -> Item? {
        guard let index = order.firstIndex(of: item) else { return nil }
        position = index
        return current
    }

    /// Starts playing `item` from the given list.
    mutating func start(with item: Item, in list: [Item]) {
        // Choosing the current track again from the same list keeps the play order,
        // so reopening the player does not mix up a shuffle
        if item == current && list == items { return }
        items = list
        arrange(startingAt: item)
    }

    /// Turns shuffle on or off without changing the current track.
    mutating func setShuffle(_ on: Bool) {
        isShuffled = on
        if let current { arrange(startingAt: current) }
    }

    /// Moves forward one track. At the end it goes back to the start if `wrap` is true,
    /// otherwise it stays where it is and returns nil.
    mutating func moveToNext(wrap: Bool) -> Item? {
        guard current != nil else { return nil }
        if position + 1 < order.count {
            position += 1
        } else if wrap {
            position = 0
        } else {
            return nil
        }
        return current
    }

    /// Moves back one track. With shuffle on, this retraces the tracks just played.
    mutating func moveToPrevious() -> Item? {
        guard current != nil else { return nil }
        position = (position - 1 + order.count) % order.count
        return current
    }

    /// Takes a track out of the queue. Removing the current track empties the queue.
    mutating func remove(_ item: Item) {
        if item == current {
            items = []
            order = []
            position = 0
            return
        }
        items.removeAll { $0 == item }
        if let index = order.firstIndex(of: item) {
            order.remove(at: index)
            // Everything after the removed track moved up by one
            if index < position { position -= 1 }
        }
    }

    /// Builds the play order. Shuffled: this track first, then every other track once.
    private mutating func arrange(startingAt item: Item) {
        if isShuffled {
            order = [item] + items.filter { $0 != item }.shuffled()
            position = 0
        } else {
            order = items
            position = items.firstIndex(of: item) ?? 0
        }
    }
}
