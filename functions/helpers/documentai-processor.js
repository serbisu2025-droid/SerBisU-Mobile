const { DocumentProcessorServiceClient } = require("@google-cloud/documentai").v1;

// Initialize Document AI client
const client = new DocumentProcessorServiceClient();

/**
 * Philippine ID Schema for Document AI Custom Extractor (Gemini)
 * This schema guides the Gemini model to extract specific fields from Philippine IDs
 */
const philippineIDSchema = {
  displayName: "Philippine ID Document",
  description: "Schema for extracting data from Philippine National ID and Driver's License",
  entityTypes: [
    // Common fields for both documents
    {
      displayName: "Full Name",
      name: "full_name",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Complete name of the person",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "First Name",
      name: "given_name",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Given name or first name",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Last Name",
      name: "family_name",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Family name or surname",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Middle Name",
      name: "middle_name",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Middle name",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Date of Birth",
      name: "date_of_birth",
      baseTypes: ["date"],
      properties: [{
        name: "value",
        displayName: "Birth date in any standard format",
        valueType: "date",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Sex/Gender",
      name: "sex",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Sex or gender (Male/Female/M/F)",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Address",
      name: "address",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Complete residential address",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    // National ID specific fields
    {
      displayName: "PCN Number",
      name: "id_number",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "PhilSys Control Number - 16 digits in format 1234-5678-9012-3456",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Blood Type",
      name: "blood_type",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Blood type (e.g., A+, O+, B-, AB+)",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Place of Birth",
      name: "place_of_birth",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Place or city of birth",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    // Driver's License specific fields
    {
      displayName: "License Number",
      name: "license_number",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Philippine Driver's License number (format: N01-12-345678)",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Expiry Date",
      name: "expiration_date",
      baseTypes: ["date"],
      properties: [{
        name: "value",
        displayName: "License expiration date",
        valueType: "date",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Issue Date",
      name: "issue_date",
      baseTypes: ["date"],
      properties: [{
        name: "value",
        displayName: "License issue date",
        valueType: "date",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "Nationality",
      name: "nationality",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "Nationality (typically Filipino for Philippine IDs)",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    },
    {
      displayName: "License Class/Restrictions",
      name: "license_class",
      baseTypes: ["text"],
      properties: [{
        name: "value",
        displayName: "License class and restriction codes (e.g., 1,2,3)",
        valueType: "string",
        occurrenceType: "OPTIONAL_ONCE"
      }]
    }
  ]
};

/**
 * Field mapping for entity types to standardized field names
 */
const fieldMapping = {
  // National ID fields
  full_name: "fullName",
  name: "fullName",
  given_name: "firstName",
  family_name: "lastName",
  middle_name: "middleName",
  date_of_birth: "dateOfBirth",
  dob: "dateOfBirth",
  birth_date: "dateOfBirth",
  id_number: "idNumber",
  document_id: "idNumber",
  national_id: "idNumber",
  address: "address",
  street_address: "address",
  expiration_date: "expiryDate",
  expiry_date: "expiryDate",
  issue_date: "issueDate",
  sex: "gender",
  gender: "gender",
  nationality: "nationality",
  place_of_birth: "placeOfBirth",
  blood_type: "bloodType",
  // Driver's License fields
  license_number: "licenseNumber",
  dl_number: "licenseNumber",
  license_class: "licenseClass",
  restrictions: "restrictions",
  conditions: "conditions",
};

/**
 * Validate Document AI configuration
 * @param {Object} config - Configuration object
 * @returns {Object} Validated config or throws error
 */
function validateConfig(config) {
  const { projectId, processorId, location } = config;

  if (!projectId || !processorId) {
    console.error("Document AI not configured. Missing PROJECT_ID or PROCESSOR_ID");
    throw new Error("Document processing service is not configured");
  }

  if (processorId === "YOUR_PROCESSOR_ID_HERE") {
    console.error("Document AI Processor ID not set in .env file");
    throw new Error("Document processing service is not properly configured");
  }

  console.log(`Using processor: ${processorId} in location: ${location}`);
  if (config.version) {
    console.log(`Using Gemini version: ${config.version}`);
  }

  return config;
}

/**
 * Build processor name with optional version
 * @param {Object} config - Configuration object
 * @returns {string} Processor name
 */
function buildProcessorName(config) {
  const { projectId, processorId, location, version } = config;
  const loc = location || "us";

  if (version) {
    return `projects/${projectId}/locations/${loc}/processors/${processorId}/processorVersions/${version}`;
  }
  return `projects/${projectId}/locations/${loc}/processors/${processorId}`;
}

/**
 * Extract entities from Document AI response
 * @param {Object} document - Document AI response document
 * @returns {Object} Extracted entities mapped to standardized names
 */
function extractEntities(document) {
  const entities = {};
  let documentType = null;

  if (!document.entities || document.entities.length === 0) {
    console.log("No entities found in document");
    return { entities: {}, documentType: "unknown" };
  }

  console.log(`Found ${document.entities.length} entities`);

  // Process each entity
  document.entities.forEach((entity) => {
    const entityType = entity.type;
    const mappedName = fieldMapping[entityType] || entityType;

    // Extract value from entity
    let value = null;
    if (entity.properties && entity.properties.length > 0) {
      // Get value from first property
      const firstProp = entity.properties[0];
      if (firstProp.textAnchor) {
        value = firstProp.textAnchor.textSegments
          ?.map((seg) => {
            const startIdx = parseInt(seg.startIndex || "0");
            const endIdx = parseInt(seg.endIndex || "0");
            return document.text?.substring(startIdx, endIdx) || "";
          })
          .join(" ")
          .trim();
      } else if (firstProp.dateValue) {
        value = firstProp.dateValue;
      } else if (firstProp.normalizedValue) {
        value = firstProp.normalizedValue.textValue || firstProp.normalizedValue.dateValue;
      }
    } else if (entity.textAnchor) {
      // Direct text extraction
      value = entity.textAnchor.textSegments
        ?.map((seg) => {
          const startIdx = parseInt(seg.startIndex || "0");
          const endIdx = parseInt(seg.endIndex || "0");
          return document.text?.substring(startIdx, endIdx) || "";
        })
        .join(" ")
        .trim();
    }

    if (value) {
      entities[mappedName] = value;
      console.log(`  ${entityType} -> ${mappedName}: ${value} (confidence: ${(entity.confidence || 0) * 100}%)`);
    }
  });

  return { entities, documentType };
}

/**
 * Infer document type from extracted entities
 * @param {Object} entities - Extracted entities
 * @returns {string} Document type
 */
function inferDocumentType(entities) {
  if (entities.licenseNumber || entities.licenseClass) {
    return "Driver's License";
  } else if (entities.idNumber || entities.nationalId) {
    return "National ID";
  } else {
    return "Government ID";
  }
}

/**
 * Calculate average confidence from entities
 * @param {Array} entities - Array of entity objects
 * @returns {number} Average confidence score
 */
function calculateAverageConfidence(entities) {
  if (!entities || entities.length === 0) {
    return 0;
  }

  const sum = entities.reduce((acc, entity) => acc + (entity.confidence || 0), 0);
  return sum / entities.length;
}

/**
 * Process document using Google Document AI
 * 
 * @param {string} imageBase64 - Base64 encoded image
 * @param {Object} config - Configuration object
 * @returns {Promise<Object>} Processed document data
 */
async function processDocument(imageBase64, config) {
  try {
    // Validate configuration
    validateConfig(config);

    // Build processor name
    const processorName = buildProcessorName(config);

    // Prepare the document request
    // For Gemini Custom Extractors:
    // Option 1: If fields are defined in Workbench, don't use schemaOverride
    // Option 2: If no fields in Workbench, use schemaOverride for zero-shot extraction
    // 
    // Try WITHOUT schemaOverride first (if processor has fields in Workbench, this will work)
    // If you get "processor has no schema" error, uncomment schemaOverride below
    const processRequest = {
      name: processorName,
      rawDocument: {
        content: imageBase64,
        mimeType: "image/jpeg",
      },
      processOptions: {
        // schemaOverride: philippineIDSchema, // Uncomment if processor has no fields in Workbench
        ocrConfig: {
          enableImageQualityScores: true,
          enableNativePdfParsing: false,
          computeStyleInfo: false
        }
      }
    };

    console.log("Sending document to Document AI...");
    console.log(`Processor: ${processorName}`);

    // Process the document with Gemini
    const [result] = await client.processDocument(processRequest);
    const { document } = result;

    if (!document) {
      throw new Error("No document returned from Document AI");
    }

    console.log("Document processed successfully");

    // Extract entities
    const { entities, documentType: detectedType } = extractEntities(document);

    // Extract raw text
    const extractedText = document.text || "";
    console.log(`Extracted text length: ${extractedText.length} characters`);

    // Infer document type if not set
    if (!entities.documentType) {
      entities.documentType = inferDocumentType(entities);
    }

    // Calculate overall confidence
    const averageConfidence = calculateAverageConfidence(document.entities);

    console.log(`Average confidence: ${(averageConfidence * 100).toFixed(1)}%`);
    console.log(`Extracted entities: ${JSON.stringify(entities)}`);

    // Return processed data
    return {
      success: true,
      text: extractedText,
      entities,
      confidence: averageConfidence,
      documentType: entities.documentType || detectedType || "unknown",
      processorUsed: config.processorId,
      timestamp: new Date().toISOString(),
    };
  } catch (error) {
    console.error("Document AI processing error:", error);
    throw error; // Re-throw to be handled by caller
  }
}

module.exports = {
  processDocument,
  philippineIDSchema,
  fieldMapping,
};
