# Phase 1: the application, step by step

Code is in the `url-shortener` folder.

## 1.2 API (`api/main.py`)
FastAPI endpoints to shorten and redirect. Links were first kept in a dictionary, so a restart lost them.

## 1.3 PostgreSQL
| Choice | Why |
|---|---|
| `migrate.py` separate from the API | Tables are created once, not by every API copy. Becomes a Kubernetes Job in 3.8 |
| `DATABASE_URL` environment variable | Same image everywhere; becomes a Secret |
| `%s` placeholders in SQL | Prevents SQL injection |
| `/healthz` and `/readyz` | Alive is not the same as ready. Become liveness and readiness probes |

## 1.4 Redis and worker (`worker/worker.py`)
| Choice | Why |
|---|---|
| `lpush` / `brpop` | A simple first-in, first-out queue |
| Redirect still works if Redis is down | A lost count is better than a broken link |
| Worker puts the click back if the database fails | It is retried later |
| `SIGTERM` handler | Kubernetes sends it before stopping a Pod; the worker finishes cleanly |

Limit: if the worker is killed between taking a click and saving it, that click is lost.

## 1.5 Page title (`api/title.py`)
Time and size limits stop a slow or huge page from tying up the API. It does **not** yet block private addresses (SSRF). Squid and NetworkPolicy fix that in phase 4, so do not expose the app before then.

## 1.6 Frontend (`frontend/`)
Nginx serves the page and forwards `/api/` and `/r/` to the API. The page uses `textContent`, so a hostile page title cannot run as script.

## 1.7 Docker Compose (`compose.yaml`)
| Setting | Meaning |
|---|---|
| `build` | Make the image from a Dockerfile |
| `healthcheck` + `depends_on` | Start in the right order |
| `service_completed_successfully` | Wait for the migration to finish |
| `volumes: db-data` | Data survives `docker compose down` |
| Service names (`db`, `redis`, `api`) | Work as hostnames, like Kubernetes Services |
| `USER 10001` in Dockerfiles | Containers do not run as root |

## Commands
| Command | Meaning |
|---|---|
| `docker compose up --build -d` | Build and start in the background |
| `docker compose ps -a` | Status of all services |
| `docker compose logs -f api worker` | Follow logs |
| `docker compose stop worker` | Stop one service |
| `docker compose down` | Stop and remove containers, keep data |
| `docker compose down -v` | Also **delete the database data** |

## Try it yourself
1. Stop the worker, click a short link, start the worker, refresh the count.
2. Stop the database. Which of `/healthz` and `/readyz` fails? (Run these inside the API container.)

## Interview questions
1. Why is click counting done by a separate worker?
2. What is the difference between liveness and readiness?
3. Why copy `requirements.txt` before the code in a Dockerfile?
