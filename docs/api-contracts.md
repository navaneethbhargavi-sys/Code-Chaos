API Contracts

1. Purpose

This document defines the proposed API communication standards for Denver.

The backend will expose REST APIs using FastAPI. Other components will communicate with the backend using HTTP requests and JSON payloads.

This document is an initial planning specification. Final endpoints and schemas require team approval.

2. API Standards

- Protocol: HTTPS in production.
- Architecture: REST.
- Data format: JSON.
- Backend framework: FastAPI.
- API prefix: "/api/v1" (proposed).
- Authentication: Bearer tokens.
- Content-Type: "application/json".

3. Authentication

Protected endpoints will require an authenticated user.

Proposed request header:

Authorization: Bearer <access_token>

The backend must validate the token and determine the user's authorized business context.

Authentication and authorization must be handled separately.

4. Proposed API Modules

Authentication

- User authentication and session validation.
- User identity retrieval.

Business Management

- Create and retrieve business profiles.
- Update business information.
- Manage assistant settings.

Services and Pricing

- Create and retrieve services.
- Update service information.
- Manage pricing.

Availability and Appointments

- Retrieve available appointment slots.
- Create appointments.
- Retrieve appointment information.
- Cancel appointments.

Customers and Conversations

- Retrieve customer records.
- Create and manage customer records.
- Retrieve conversation history.

Orders

- Retrieve order information.
- Create and update authorized order workflows.

AI Gateway

- Receive AI processing requests.
- Communicate with the AI engine.
- Validate AI workflow requests.
- Return AI execution results.

5. Example Request

Proposed appointment workflow payload:

{
  "business_id": "business_123",
  "customer_id": "customer_456",
  "parameters": {
    "service_id": "service_789",
    "slot_id": "slot_001"
  }
}

The backend must verify that the customer, service, and appointment slot belong to the correct business before executing the operation.

6. Standard Response Format

Success Response

{
  "success": true,
  "data": {},
  "message": "Request completed successfully"
}

Error Response

{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Invalid request data"
  }
}

7. HTTP Status Codes

Status| Meaning
200| Successful request
201| Resource created
400| Invalid request
401| Authentication required
403| Permission denied
404| Resource not found
409| Resource conflict
422| Validation error
500| Internal server error
502| AI service or upstream service error

8. Security Requirements

- Validate all incoming requests.
- Authenticate protected API requests.
- Enforce business-level data isolation.
- Never trust business IDs supplied by clients without authorization checks.
- Do not expose database credentials or AI service secrets.
- Restrict AI workflow execution to authorized operations.
- Require explicit confirmation for sensitive actions.

9. Reliability Requirements

- Use idempotency protection for operations where duplicate execution could cause problems.
- Handle AI service timeouts.
- Return consistent error responses.
- Log relevant failures without exposing sensitive information.
- Validate workflow execution results.

10. OpenAPI Documentation

FastAPI will generate interactive API documentation through OpenAPI.

Expected development endpoints:

- "/docs" — Swagger UI.
- "/redoc" — ReDoc.
- "/openapi.json" — OpenAPI specification.

11. Pending Decisions

The following details require team discussion:

- Final endpoint paths and HTTP methods.
- Exact request and response schemas.
- Supabase authentication token validation approach.
- Business ownership and authorization rules.
- AI Gateway request and response contracts.
- Booking and cancellation idempotency strategy.
- Error codes and retry behavior.
- Final MVP API scope.

---

Project: Denver Code & Chaos
Document: Initial API Contract Specification
Status: Draft — Pending Team Review
