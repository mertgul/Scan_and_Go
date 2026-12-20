import 'dart:math';

class PathNode {
  final int x;
  final int y;
  int gCost = 0;
  int hCost = 0;
  PathNode? parent;

  PathNode(this.x, this.y);

  int get fCost => gCost + hCost;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PathNode && runtimeType == other.runtimeType && x == other.x && y == other.y;

  @override
  int get hashCode => x.hashCode ^ y.hashCode;
}

class Pathfinder {
  static const int empty = 0;
  static const int obstacle = 1;
  static const int exitGate = 2;
  static const int entryGate = 3;

  // Checks if a point is within boundaries and not an obstacle
  static bool isWalkable(List<List<int>> grid, int x, int y) {
    if (grid.isEmpty) return false;
    final height = grid.length;
    final width = grid[0].length;
    if (x < 0 || x >= width || y < 0 || y >= height) return false;
    return grid[y][x] != obstacle; // 1 means obstacle shelf
  }

  // Returns the closest walkable coordinate to a given point if it falls on an obstacle
  static Point<int> getClosestWalkable(List<List<int>> grid, Point<int> point) {
    if (grid.isEmpty) return point;
    if (isWalkable(grid, point.x, point.y)) return point;

    final height = grid.length;
    final width = grid[0].length;

    // Search in concentric squares
    for (int r = 1; r < max(width, height); r++) {
      for (int dx = -r; dx <= r; dx++) {
        for (int dy = -r; dy <= r; dy++) {
          if (dx.abs() != r && dy.abs() != r) continue; // Only check the border
          final tx = point.x + dx;
          final ty = point.y + dy;
          if (isWalkable(grid, tx, ty)) {
            return Point<int>(tx, ty);
          }
        }
      }
    }
    return point;
  }

  // A-Star (A*) Shortest Path Algorithm
  static List<Point<int>> findPath(List<List<int>> grid, Point<int> start, Point<int> end) {
    if (grid.isEmpty) return [];

    final startWalkable = getClosestWalkable(grid, start);
    final endWalkable = getClosestWalkable(grid, end);

    final openSet = <PathNode>[];
    final closedSet = <Point<int>>{};

    final startNode = PathNode(startWalkable.x, startWalkable.y);
    final endNode = PathNode(endWalkable.x, endWalkable.y);

    openSet.add(startNode);

    while (openSet.isNotEmpty) {
      // Find node with lowest fCost
      PathNode currentNode = openSet[0];
      for (int i = 1; i < openSet.length; i++) {
        if (openSet[i].fCost < currentNode.fCost ||
            (openSet[i].fCost == currentNode.fCost && openSet[i].hCost < currentNode.hCost)) {
          currentNode = openSet[i];
        }
      }

      openSet.remove(currentNode);
      final currentPt = Point<int>(currentNode.x, currentNode.y);
      closedSet.add(currentPt);

      // Found the path!
      if (currentNode.x == endNode.x && currentNode.y == endNode.y) {
        final path = <Point<int>>[];
        PathNode? temp = currentNode;
        while (temp != null) {
          path.add(Point<int>(temp.x, temp.y));
          temp = temp.parent;
        }
        return path.reversed.toList();
      }

      // Check neighbors (horizontal and vertical moves only)
      final directions = [
        Point<int>(0, 1),
        Point<int>(0, -1),
        Point<int>(1, 0),
        Point<int>(-1, 0),
      ];

      for (var dir in directions) {
        final nx = currentNode.x + dir.x;
        final ny = currentNode.y + dir.y;
        final neighborPt = Point<int>(nx, ny);

        if (!isWalkable(grid, nx, ny) || closedSet.contains(neighborPt)) {
          continue;
        }

        // Calculate cost to neighbor
        final int movementCost = currentNode.gCost + 1;
        
        // Find if neighbor already in openSet
        PathNode? openNode;
        for (var node in openSet) {
          if (node.x == nx && node.y == ny) {
            openNode = node;
            break;
          }
        }

        if (openNode == null) {
          final newNode = PathNode(nx, ny);
          newNode.gCost = movementCost;
          // Manhattan distance heuristic
          newNode.hCost = (nx - endNode.x).abs() + (ny - endNode.y).abs();
          newNode.parent = currentNode;
          openSet.add(newNode);
        } else if (movementCost < openNode.gCost) {
          openNode.gCost = movementCost;
          openNode.parent = currentNode;
        }
      }
    }

    // Return empty list if no path found
    return [];
  }

  // TSP (Traveling Salesperson) solver to optimize the routing order of item targets
  // and join them into a single continuous path from entryGate to exitGate
  static Map<String, dynamic> optimizeRoute({
    required List<List<int>> grid,
    required Point<int> entry,
    required Point<int> exit,
    required List<Map<String, dynamic>> itemsToVisit, // List of {'point': Point<int>, 'label': String}
  }) {
    if (grid.isEmpty) {
      return {
        'path': <Point<int>>[],
        'stops': <Map<String, dynamic>>[],
      };
    }

    final entryPt = getClosestWalkable(grid, entry);
    final exitPt = getClosestWalkable(grid, exit);

    final unvisited = List<Map<String, dynamic>>.from(itemsToVisit);
    final orderedStops = <Map<String, dynamic>>[];
    final fullPath = <Point<int>>[];

    Point<int> currentLoc = entryPt;

    // Nearest Neighbor TSP heuristic
    while (unvisited.isNotEmpty) {
      int bestIdx = 0;
      List<Point<int>> bestPath = [];
      int minDistance = 999999;

      for (int i = 0; i < unvisited.length; i++) {
        final targetPt = getClosestWalkable(grid, unvisited[i]['point']);
        final path = findPath(grid, currentLoc, targetPt);
        
        // Use path length as true grid-distance heuristic
        final int dist = path.isNotEmpty ? path.length : (targetPt.x - currentLoc.x).abs() + (targetPt.y - currentLoc.y).abs() * 10;
        if (dist < minDistance) {
          minDistance = dist;
          bestIdx = i;
          bestPath = path;
        }
      }

      final visitedItem = unvisited.removeAt(bestIdx);
      orderedStops.add({
        'label': visitedItem['label'],
        'point': visitedItem['point'],
      });

      // Append segment (skip start element of next segment to avoid duplicates)
      if (bestPath.isNotEmpty) {
        if (fullPath.isNotEmpty) {
          fullPath.addAll(bestPath.skip(1));
        } else {
          fullPath.addAll(bestPath);
        }
        currentLoc = bestPath.last;
      } else {
        // Direct jump if no path found
        final targetPt = getClosestWalkable(grid, visitedItem['point']);
        fullPath.add(targetPt);
        currentLoc = targetPt;
      }
    }

    // Add final path from last item to exit gate
    final finalSegment = findPath(grid, currentLoc, exitPt);
    if (finalSegment.isNotEmpty) {
      if (fullPath.isNotEmpty) {
        fullPath.addAll(finalSegment.skip(1));
      } else {
        fullPath.addAll(finalSegment);
      }
    } else {
      fullPath.add(exitPt);
    }

    return {
      'path': fullPath,
      'stops': orderedStops,
    };
  }

  // Returns default 10x10 grid layout if none exists
  static List<List<int>> getDefaultLayout() {
    return [
      [3, 0, 1, 1, 0, 1, 1, 0, 0, 2], // 3: Entry at (0, 0), 2: Exit at (9, 0)
      [0, 0, 1, 1, 0, 1, 1, 0, 0, 0],
      [0, 0, 0, 0, 0, 0, 0, 0, 1, 0],
      [1, 1, 0, 1, 1, 0, 1, 1, 1, 0], // Obstacles (shelves)
      [1, 1, 0, 1, 1, 0, 1, 1, 0, 0],
      [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      [0, 1, 1, 0, 1, 1, 0, 1, 1, 0],
      [0, 1, 1, 0, 1, 1, 0, 1, 1, 0],
      [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    ];
  }
}
