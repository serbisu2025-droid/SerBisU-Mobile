const { onRequest } = require("firebase-functions/v2/https");
const express = require("express");
const cors = require("cors");
const axios = require("axios");

const app = express();

// Configure CORS
const corsOptions = {
  origin: true, // Allow all origins
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'Origin', 'Accept'],
  preflightContinue: false,
  optionsSuccessStatus: 204
};

app.use(cors(corsOptions));

// Handle preflight requests explicitly
app.options('*', (req, res) => {
  res.header('Access-Control-Allow-Origin', '*');
  res.header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.header('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-Requested-With, Origin, Accept');
  res.status(204).end();
});

// Helper function to get API keys safely
function getApiKeys() {
  try {
    // Use environment variables (for deployed functions)
    if (process.env.GOOGLE_PLACES_API_KEY) {
      return {
        googlePlaces: process.env.GOOGLE_PLACES_API_KEY,
      };
    }

    // Fallback for local development
    return {
      googlePlaces: "AIzaSyDenm1BTRnKlWiFIHG3HkxVLdP0j4p08w8",
    };
  } catch (error) {
    console.error('Error getting API keys:', error);
    return {
      googlePlaces: "AIzaSyDenm1BTRnKlWiFIHG3HkxVLdP0j4p08w8",
    };
  }
}

// Health check / Root route
app.get("/", (req, res) => {
  res.json({ status: "Maps service is active", timestamp: new Date().toISOString() });
});

// ✅ Updated: Restrict Search to the Philippines
app.get("/places", async (req, res) => {
  try {
    const { input } = req.query; // Get user input from query params

    if (!input) {
      return res.status(400).json({ error: "Input query is required" });
    }

    const apiKeys = getApiKeys();
    console.log("Searching places for:", input);

    // Google Places API request with Philippines restriction
    const response = await axios.get(
      `https://maps.googleapis.com/maps/api/place/autocomplete/json`,
      {
        params: {
          input,
          components: "country:PH", // ✅ Restrict to the Philippines
          key: apiKeys.googlePlaces,
        },
      }
    );

    res.json(response.data); // Send API response back to client
  } catch (error) {
    console.error("Error fetching places:", error.response?.data || error.message);
    res.status(500).json({ error: error.message });
  }
});

// Geocode a free-form address to lat/lng (country restricted to PH)
app.get("/geocode", async (req, res) => {
  try {
    const { address } = req.query;
    if (!address || !address.toString().trim()) {
      return res.status(400).json({ success: false, error: "address is required" });
    }

    const apiKeys = getApiKeys();
    const response = await axios.get(
      `https://maps.googleapis.com/maps/api/geocode/json`,
      {
        params: {
          address,
          components: "country:PH",
          key: apiKeys.googlePlaces,
        },
        timeout: 15000,
      }
    );

    if (!response.data || response.data.status !== "OK") {
      return res.status(400).json({
        success: false,
        error: response.data?.status || "No results",
        details: response.data?.error_message
      });
    }

    const best = response.data.results[0];
    const location = best.geometry && best.geometry.location ? best.geometry.location : null;
    if (!location) {
      return res.status(404).json({ success: false, error: "No location in result" });
    }

    return res.status(200).json({ success: true, lat: location.lat, lng: location.lng, result: best });
  } catch (error) {
    console.error("/geocode error:", error.response?.data || error.message);
    return res.status(500).json({ success: false, error: error.message });
  }
});

// Get place details by place_id
app.get("/place-details", async (req, res) => {
  try {
    const { place_id } = req.query;
    if (!place_id || !place_id.toString().trim()) {
      return res.status(400).json({ success: false, error: "place_id is required" });
    }

    const apiKeys = getApiKeys();
    const response = await axios.get(
      `https://maps.googleapis.com/maps/api/place/details/json`,
      {
        params: {
          place_id,
          key: apiKeys.googlePlaces,
        },
        timeout: 15000,
      }
    );

    if (!response.data || response.data.status !== "OK") {
      return res.status(400).json({
        success: false,
        error: response.data?.status || "No results"
      });
    }

    return res.status(200).json({
      success: true,
      result: response.data.result
    });
  } catch (error) {
    console.error("/place-details error:", error.response?.data || error.message);
    return res.status(500).json({ success: false, error: error.message });
  }
});

// Reverse geocode: convert lat/lng to address
app.get("/reverse-geocode", async (req, res) => {
  try {
    const { lat, lng } = req.query;
    console.log(`Reverse geocoding: ${lat}, ${lng}`);

    if (!lat || !lng) {
      return res.status(400).json({ success: false, error: "lat and lng are required" });
    }

    const apiKeys = getApiKeys();
    const response = await axios.get(
      `https://maps.googleapis.com/maps/api/geocode/json`,
      {
        params: {
          latlng: `${lat},${lng}`,
          key: apiKeys.googlePlaces,
        },
        timeout: 15000,
      }
    );

    console.log("Google Geocode Response Status:", response.data.status);

    if (!response.data || response.data.status !== "OK") {
      return res.status(400).json({
        success: false,
        error: response.data?.status || "No results",
        details: response.data?.error_message
      });
    }

    return res.status(200).json({
      success: true,
      results: response.data.results
    });
  } catch (error) {
    console.error("/reverse-geocode error:", error.response?.data || error.message);
    return res.status(500).json({ success: false, error: error.message });
  }
});

// Global error handler
app.use((error, req, res, next) => {
  console.error('Global error handler caught:', error);
  res.status(500).json({
    success: false,
    error: "Internal server error",
    message: error.message
  });
});

// Export the generic function
exports.maps = onRequest(app);
