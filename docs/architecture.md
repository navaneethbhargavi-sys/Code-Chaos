System Architecture

1. Overview

Denver follows a modular architecture in which the frontend, backend, database, and AI engine operate as separate components.

The backend acts as the central integration layer, connecting the user interface, database, and AI engine.

2. System Components

2.1 Frontend

Responsibilities:

- Provide the business dashboard.
- Allow businesses to configure their accounts and assistants.
- Display customer interactions and business information.
- Send requests to backend APIs.
- Display responses and operation results.

2.2 Backend — FastAPI

Responsibilities:

- Expose REST API endpoints.
- Handle authentication and authorization.
- Enforce business-level data isolation.
- Validate incoming requests.
- Manage business information and operational workflows.
- Communicate with the AI engine.
- Handle errors, logging, and integrations.

2.3 Database — Supabase

Responsibilities:

- Store user and business information.
- Store customer and operational records.
- Manage persistent application data.
- Support authentication through Supabase Auth.
- Enforce appropriate access controls.

2.4 AI Engine

The AI engine uses Python and Qwen3 through Ollama.

Responsibilities:

- Understand customer messages.
- Support multilingual interactions.
- Identify relevant business operations.
- Request authorized workflow execution through backend APIs.
- Generate customer-facing responses.

The AI engine must not directly access the application database.

3. High-Level Communication Flow

1. A customer or business user interacts with the frontend.
2. The frontend sends an HTTP request to the FastAPI backend.
3. The backend authenticates and authorizes the request.
4. The backend reads or updates the appropriate Supabase records.
5. When AI processing is required, the backend communicates with the AI engine.
6. The AI engine requests authorized operations through backend APIs.
7. The backend validates and executes permitted operations.
8. The result is returned to the frontend.

4. Architecture Diagram

             FRONTEND
                 |
                 | HTTP / REST
                 v
          FASTAPI BACKEND
             /       \
            /         \
           v           v
      SUPABASE       AI ENGINE
      DATABASE       (Qwen3)
           ^           |
           |           |
           +-----------+
        Authorized API
          communication

5. Security Principles

- Authenticate users before accessing protected resources.
- Enforce business-level authorization.
- Prevent cross-business data access.
- Keep secrets and credentials out of source control.
- Validate all incoming API requests.
- Restrict AI operations to explicitly authorized backend workflows.
- Require confirmation for sensitive operations where appropriate.

6. Integration Principles

- Use REST APIs and JSON for communication.
- Maintain clear API contracts.
- Keep frontend, backend, and AI components modular.
- Use consistent error responses.
- Document request and response schemas.
- Test integrations independently before end-to-end deployment.

7. Important Design Decisions

The following details remain subject to team confirmation:

- Final database schema.
- API endpoint naming and versioning.
- Authentication token flow.
- AI gateway communication protocol.
- Workflow execution and idempotency rules.
- Deployment and hosting infrastructure.
- Exact MVP feature scope.

8. Current Status

Planning and Design Phase

This document describes the proposed high-level architecture. It is not yet a finalized implementation specification.

---

Project: Denver Code & Chaos
Backend: FastAPI
Database: Supabase / PostgreSQL
AI: Python / Qwen3 / Ollama
