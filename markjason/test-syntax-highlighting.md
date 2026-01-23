# Syntax Highlighting Test

## Swift

```swift
import Foundation

struct Person {
    let name: String
    var age: Int = 25

    func greet() -> String {
        return "Hello, \(name)!"
    }
}

let alice = Person(name: "Alice")
print(alice.greet()) // Output: Hello, Alice!
```

## JavaScript

```javascript
const fetchData = async (url) => {
    try {
        const response = await fetch(url);
        const data = await response.json();
        return data;
    } catch (error) {
        console.error("Failed:", error);
    }
};

// Arrow function with default parameter
const multiply = (a, b = 2) => a * b;
console.log(multiply(5)); // 10
```

## Python

```python
from typing import List, Optional

class DataProcessor:
    """Processes data with various transformations."""

    def __init__(self, data: List[int]):
        self.data = data
        self._cache = None

    def transform(self, factor: float = 1.5) -> List[float]:
        # Apply transformation
        return [x * factor for x in self.data]

# Usage
processor = DataProcessor([1, 2, 3, 4, 5])
result = processor.transform(2.0)
print(f"Result: {result}")  # [2.0, 4.0, 6.0, 8.0, 10.0]
```

## JSON

```json
{
    "name": "markjason",
    "version": "1.0.0",
    "features": ["syntax-highlighting", "tables", "fast-rendering"],
    "config": {
        "maxCacheSize": 100,
        "autoSave": true,
        "theme": null
    }
}
```

## Rust

```rust
use std::collections::HashMap;

fn main() {
    let mut scores: HashMap<String, i32> = HashMap::new();
    scores.insert(String::from("Alice"), 95);
    scores.insert(String::from("Bob"), 87);

    for (name, score) in &scores {
        println!("{}: {}", name, score);
    }

    let result = scores.get("Alice").unwrap_or(&0);
    println!("Alice's score: {}", result);
}
```

## Go

```go
package main

import (
    "fmt"
    "sync"
)

func worker(id int, wg *sync.WaitGroup) {
    defer wg.Done()
    fmt.Printf("Worker %d starting\n", id)
    // Simulate work
    fmt.Printf("Worker %d done\n", id)
}

func main() {
    var wg sync.WaitGroup

    for i := 1; i <= 3; i++ {
        wg.Add(1)
        go worker(i, &wg)
    }

    wg.Wait()
    fmt.Println("All workers completed")
}
```

## Shell

```bash
#!/bin/bash

# Configuration
readonly CONFIG_DIR="${HOME}/.config/myapp"
readonly LOG_FILE="/var/log/myapp.log"

function setup_environment() {
    if [ ! -d "$CONFIG_DIR" ]; then
        mkdir -p "$CONFIG_DIR"
        echo "Created config directory"
    fi
}

# Main execution
setup_environment
echo "Setup complete" | tee -a "$LOG_FILE"

for file in *.txt; do
    echo "Processing: $file"
done
```

## SQL

```sql
SELECT
    u.name,
    u.email,
    COUNT(o.id) AS order_count,
    SUM(o.total) AS total_spent
FROM users u
LEFT JOIN orders o ON u.id = o.user_id
WHERE u.created_at >= '2024-01-01'
    AND u.status = 'active'
GROUP BY u.id, u.name, u.email
HAVING COUNT(o.id) > 5
ORDER BY total_spent DESC
LIMIT 10;
```

## HTML

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>My Page</title>
</head>
<body>
    <header>
        <h1>Welcome</h1>
        <nav>
            <a href="/home">Home</a>
            <a href="/about">About</a>
        </nav>
    </header>
    <main id="content">
        <!-- Main content here -->
    </main>
</body>
</html>
```

## CSS

```css
:root {
    --primary-color: #3b82f6;
    --spacing: 1rem;
}

.container {
    display: flex;
    flex-direction: column;
    gap: var(--spacing);
    max-width: 1200px;
    margin: 0 auto;
}

.button {
    background-color: var(--primary-color);
    color: white;
    padding: 0.5rem 1rem;
    border-radius: 4px;
    transition: opacity 0.2s ease;
}

.button:hover {
    opacity: 0.9;
}
```
