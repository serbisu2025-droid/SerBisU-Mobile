const { onCall } = require("firebase-functions/v2/https");
const { processDocument: processDocumentAI } = require("./helpers/documentai-processor");

// Load environment variables from .env file (for local development)
// In production, these should be set in Firebase Console
try {
  require('dotenv').config();
  console.log('✅ Loaded .env file (if exists)');
} catch (e) {
  console.log('ℹ️ dotenv not available, using environment variables from Firebase');
}

/**
 * Cloud Function: Process document using Google Document AI
 * 
 * Extracts text and entities from Philippine ID documents (National ID, Driver's License)
 * 
 * @param {Object} data - Request data
 * @param {string} data.imageBase64 - Base64 encoded image
 * @param {string} data.documentType - Type of document (optional, will be auto-detected)
 * @param {Object} auth - Firebase Auth context
 * @returns {Promise<Object>} Processed document data with extracted entities
 * 
 * @example
 * // Call from Flutter app:
 * const result = await functions.httpsCallable('processDocument')({
 *   imageBase64: 'base64_encoded_image_data',
 *   documentType: 'philippine_id'
 * });
 * 
 * // Response:
 * {
 *   success: true,
 *   entities: { fullName: "Juan Dela Cruz", idNumber: "1234-5678-9012-3456", ... },
 *   confidence: 0.95,
 *   documentType: "National ID",
 *   text: "raw OCR text..."
 * }
 */
exports.processDocument = onCall(
  {
    region: "us-central1", // Deploy to closest region (Singapore)
    timeoutSeconds: 60,         // Max 60 seconds for processing
    memory: "512MiB",           // Sufficient memory for image processing
    invoker: "public",          // Allow public invocations (auth handled in function)
  },
  async (request) => {
    const { data, auth } = request;

    try {
      // 🔒 SECURITY: Verify user is authenticated
      if (!auth) {
        throw new Error("User must be authenticated to use this service");
      }

      console.log(`📄 Processing document for user: ${auth.uid}`);

      // Validate required fields
      if (!data.imageBase64) {
        throw new Error("Image data is required");
      }

      // Get environment configuration
      const config = {
        projectId: process.env.DOCUMENT_AI_PROJECT_ID,
        processorId: process.env.DOCUMENT_AI_PROCESSOR_ID,
        location: process.env.DOCUMENT_AI_LOCATION || "us",
        version: process.env.DOCUMENT_AI_PROCESSOR_VERSION,
      };

      // Debug logging for configuration
      console.log('📋 Document AI Configuration:');
      console.log(`   Project ID: ${config.projectId || 'NOT SET'}`);
      console.log(`   OCR Processor ID: ${config.processorId || 'NOT SET'}`);
      console.log(`   Location: ${config.location || 'NOT SET'}`);
      console.log(`   Version: ${config.version || 'NOT SET'}`);

      // Process the document using Document AI (OCR only)
      const { firstNameHint, lastNameHint, middleNameHint } = data;
      const result = await processDocumentAI(data.imageBase64, config, { 
        firstNameHint, 
        lastNameHint, 
        middleNameHint 
      });

      console.log(`✅ Document processed successfully for user: ${auth.uid}`);
      console.log(`   Document Type: ${result.documentType}`);
      console.log(`   Confidence: ${(result.confidence * 100).toFixed(1)}%`);
      console.log(`   Fields Extracted: ${Object.keys(result.entities).length}`);

      return result;

    } catch (error) {
      console.error(`❌ Document AI processing error for user ${auth?.uid}:`, error);

      // Return user-friendly error response
      return {
        success: false,
        text: "",
        entities: {},
        confidence: 0,
        documentType: "error",
        error: error.message || "Failed to process document",
        errorDetails: process.env.NODE_ENV === "development" ? error.stack : undefined,
      };
    }
  }
);
