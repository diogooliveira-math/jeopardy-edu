# 🎯 Jeopardy EDU

[![Babashka](https://img.shields.io/badge/Babashka-1.4+-blue.svg)](https://babashka.org/)
[![Clojure](https://img.shields.io/badge/Clojure-1.11+-green.svg)](https://clojure.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

**Jeopardy-style educational quiz game with multi-class support, team scoring, and knowledge graph integration.**

Built with Babashka for fast startup (~10ms) and native executable deployment. Serves an interactive web interface for classroom Jeopardy games with persistent state, team tracking, and optional integration with a knowledge graph for concept-based question selection.

## ✨ Features

- 🎮 **Web-based Jeopardy interface** — HTML/CSS/JavaScript frontend with real-time scoring
- 👥 **Multi-class support** — Separate sessions for different classes with independent scoring
- 📊 **Team tracking** — Named teams with cumulative scores across sessions
- 📚 **Knowledge graph integration** — Link questions to concepts from your knowledge graph
- 💾 **Persistent state** — Automatic JSON persistence of game history and scores
- 🚀 **Fast startup** — Babashka native compilation (~10ms cold start)
- 🔧 **Org-mode question format** — Easy authoring in `.org` files with hierarchical structure

## 🚀 Quick Start

### Prerequisites

- [Babashka](https://babashka.org/) (tested on 1.4+)
- Modern web browser

### Installation

```bash
# Clone the repository
git clone https://github.com/diogooliveira-math/jeopardy-edu.git
cd jeopardy-edu

# Start the server (default port 7777)
bb jeopardy.bb

# Or specify custom port
bb jeopardy.bb --port 8080
```

Open http://localhost:7777 in your browser.

### Windows Quick Launch

Double-click `Jeopardy.bat` or `Jeopardy.vbs` (silent background mode).

## 📖 Usage

### Creating Questions

Questions are stored in `.org` files under `questions/` directory:

```org
* Challenge Name
** Category Name
*** 100
Pista: This is the clue text
Resposta: This is the answer
Conceito: concept_id_optional
```

Points are hierarchical: `100`, `200`, `300`, `400`, `500`.

### Game Flow

1. Start server: `bb jeopardy.bb`
2. Create/select class session
3. Add teams
4. Select question board
5. Click question → read clue → reveal answer → award points
6. Game state auto-saves to `jeopardy-data.json`

### Data Structure

```json
{
  "turmas": {
    "10A": {
      "equipas": {
        "Team Alpha": {"score": 1500},
        "Team Beta": {"score": 1200}
      },
      "historico": [...]
    }
  }
}
```

## 🛠 Technical Stack

- **Runtime:** Babashka (Clojure interpreter)
- **HTTP Server:** http-kit
- **JSON:** cheshire
- **Frontend:** Vanilla HTML/CSS/JavaScript
- **Data Persistence:** JSON files

## 📁 Project Structure

```
jeopardy-edu/
├── jeopardy.bb              # Main server script
├── jeopardy.html            # Web interface
├── jeopardy-data.json       # Persistent game state
├── questions/               # Question bank (.org files)
├── definitions/             # Knowledge graph concept definitions
├── resources/               # Static assets
└── test-suite.sh            # Integration tests
```

## 🧪 Testing

```bash
# Run full test suite
bash test-suite.sh
```

Tests cover:
- Server startup and health check
- Question parsing from `.org` files
- Team creation and scoring
- Data persistence
- Knowledge graph integration

## 🎯 Roadmap

- [ ] Sound effects on answer reveal
- [ ] Student-named teams (class roster integration)
- [ ] Cross-game league (seasonal championship)
- [ ] Mobile-responsive interface
- [ ] WebSocket for real-time multi-device sync

## 📝 License

MIT License - see [LICENSE](LICENSE) for details.

## 🤝 Contributing

Contributions welcome! This project was built for a Portuguese high school mathematics classroom but is generalizable to any subject.

## 📧 Contact

Diogo F. Oliveira — [diogolll@outlook.pt](mailto:diogolll@outlook.pt)

GitHub: [@diogooliveira-math](https://github.com/diogooliveira-math)
