from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_home_endpoint_returns_application_version():
    response = client.get("/")
    assert response.status_code == 200
    assert response.json()["message"] == "Collections API is running"
    assert "version" in response.json()


def test_health_endpoint_is_healthy_without_database_configuration():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"
