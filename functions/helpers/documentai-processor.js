const { DocumentProcessorServiceClient } = require("@google-cloud/documentai").v1;

// Load environment variables from .env file (for local development)
try {
  require('dotenv').config();
} catch (e) {
  // dotenv not available, using environment variables from Firebase
}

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
 * Note: Document OCR processors don't support versioning via /processorVersions/ path
 * @param {Object} config - Configuration object
 * @returns {string} Processor name
 */
function buildProcessorName(config) {
  const { projectId, processorId, location, version } = config;
  const loc = location || "us";

  // Document OCR processors don't support versioning
  // Detect Document OCR by checking if version contains "ocr"
  const isDocumentOCR = version && version.toLowerCase().includes("ocr");

  if (version && !isDocumentOCR) {
    // Custom Extractors support versioning
    return `projects/${projectId}/locations/${loc}/processors/${processorId}/processorVersions/${version}`;
  }
  // Document OCR or no version - use base processor path
  return `projects/${projectId}/locations/${loc}/processors/${processorId}`;
}

/**
 * Clean up OCR text by removing background patterns and repeated words
 * @param {string} text - Text to clean
 * @returns {string} Cleaned text
 */
function cleanOCRText(text) {
  if (!text) return "";
  
  // Known background words that should be removed
  const backgroundWords = ['STATISTICS', 'AUTHORITY', 'REPUBLIKA', 'PILIPINAS', 'PHILIPPINES', 'PHL', 
                          'ESTATIS', 'TISTICSA', 'AUTHORIT', 'REPUBL', 'LIPINAS', 'PPINESTATIST'];
  
  // Remove common background text patterns
  let cleaned = text;
  for (const word of backgroundWords) {
    // Remove the word if it appears (case insensitive)
    const regex = new RegExp(`\\b${word}\\b`, 'gi');
    cleaned = cleaned.replace(regex, '');
  }
  
  // Remove document header patterns
  cleaned = cleaned.replace(/\b(REPUBLIC\s+OF\s+THE\s+PHILIPPINES|PAMBANSANG\s+PAGKAKAKILANLAN|PHILIPPINE\s+IDENTIFICATION\s+CARD)\b/gi, '');
  
  // Remove repeated background words (if same background word appears 2+ times, remove all instances)
  const words = cleaned.split(/\s+/);
  const wordCount = {};
  words.forEach(word => {
    const upperWord = word.toUpperCase();
    wordCount[upperWord] = (wordCount[upperWord] || 0) + 1;
  });
  
  // Filter out known background words that appear multiple times
  const filteredWords = words.filter(word => {
    const upperWord = word.toUpperCase();
    const isBackground = backgroundWords.some(bg => upperWord.includes(bg) || bg.includes(upperWord));
    // Remove if it's a background word appearing 2+ times
    if (isBackground && wordCount[upperWord] >= 2) {
      return false;
    }
    return true;
  });
  
  return filteredWords.join(' ').replace(/\s+/g, ' ').trim();
}

/**
 * Detect document type from OCR text
 * @param {string} text - Raw OCR text from Document AI
 * @returns {string} Document type: "drivers_license" or "national_id"
 */
function detectDocumentType(text) {
  if (!text || text.length === 0) {
    return "national_id"; // Default fallback
  }

  const upperText = text.toUpperCase();
  
  // Strong indicators for Driver's License
  const dlIndicators = [
    /driver'?s?\s+license/i,
    /land\s+transportation\s+office/i,
    /lto/i,
    /license\s+no\.?/i,
    /agency\s+code/i,
    /dl\s+codes/i,
    /expiration\s+date/i,
    /eyes?\s+color/i,
    /conditions?/i,
    /\b([A-Z]\d{2}[- ]?\d{2}[- ]?\d{6})\b/ // License number pattern
  ];

  // Strong indicators for National ID
  const nationalIdIndicators = [
    /pambansang\s+pagkakakilanlan/i,
    /philippine\s+identification\s+card/i,
    /philsys/i,
    /apelyido\s*\/\s*last\s+name/i,
    /mga\s+pangalan\s*\/\s*given\s+names/i,
    /gitnang\s+apelyido\s*\/\s*middle\s+name/i,
    /petsa\s+ng\s+kapanganakan/i,
    /\b(\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4})\b/ // PCN format
  ];

  let dlScore = 0;
  let nationalIdScore = 0;

  // Count matches for Driver's License
  for (const pattern of dlIndicators) {
    if (pattern.test(text)) {
      dlScore++;
    }
  }

  // Count matches for National ID
  for (const pattern of nationalIdIndicators) {
    if (pattern.test(text)) {
      nationalIdScore++;
    }
  }

  console.log(`Document type detection - DL Score: ${dlScore}, National ID Score: ${nationalIdScore}`);

  // Return the type with higher score, default to national_id if tie
  if (dlScore > nationalIdScore) {
    console.log("Detected document type: Driver's License");
    return "drivers_license";
  } else {
    console.log("Detected document type: National ID");
    return "national_id";
  }
}

/** Garbage words to strip from end of name/value lines (physical & digital ID noise) */
const NAME_TRAILING_GARBAGE = /[\s,]*\b(STATISTICS|AUTHORITY|REPUBLIKA|PILIPINAS|PHILIPPINES|PHL|TIRAHAN|ADDRESS|ESTATIS|TISTICSA|AUTHORIT|REPUBL|LIPINAS|PPINESTATIST|PETS|DATE|BIRTH|NATIONALITY|NACIONALIDAD)\b.*$/i;

/**
 * Clean and validate a name part (last/first/middle). Allows letters, spaces, hyphens, apostrophes.
 * @param {string} raw - Raw string from OCR
 * @returns {string|null} Cleaned name or null if invalid
 */
function cleanNamePart(raw) {
  if (!raw || typeof raw !== 'string') return null;
  let s = raw
    .replace(NAME_TRAILING_GARBAGE, '')
    .replace(/\s+/g, ' ')
    .trim();
  if (s.length < 2 || s.length > 80) return null;
  // Allow letters, spaces, hyphens, apostrophes, periods (e.g. JR., SR.)
  if (!/^[A-Za-z\s\-'.]+$/.test(s)) return null;
  return s;
}

/**
 * Extract value from "Label: Value" or "Label  Value" on same line (for digital ID layout).
 * Handles colon or space-separated label-value pairs.
 * @param {string} line - Single line
 * @param {RegExp} labelPattern - Pattern for label (e.g. /last\s+name/i)
 * @returns {string|null} Value after label or null
 */
function extractSameLineLabelValue(line, labelPattern) {
  // Match "Label : Value" or "Label   Value" (colon optional for digital PDFs)
  const withColon = line.match(new RegExp(`(?:${labelPattern.source})\\s*[:\\s]+(.+)`, 'i'));
  if (withColon) return cleanNamePart(withColon[1]);
  // Match "Label" followed by space and value (no colon)
  const noColon = line.match(new RegExp(`(?:${labelPattern.source})\\s{2,}([A-Za-z][A-Za-z\\s\\-'.]{1,78})`, 'i'));
  if (noColon) return cleanNamePart(noColon[1]);
  return null;
}

/**
 * Infer last name from raw text context (e.g. line immediately after "Last Name" / "Apelyido")
 * Used when label-based extraction missed the value (digital ID odd layout).
 * @param {string} fullText - Full OCR text
 * @param {string[]} lines - Non-empty trimmed lines
 * @returns {string|null} Inferred last name or null
 */
function inferLastNameFromContext(fullText, lines) {
  const lastNameLabel = /(?:apelyido|aplevido|last\s+name|surname|family\s+name)/i;
  for (let i = 0; i < lines.length; i++) {
    if (!lastNameLabel.test(lines[i])) continue;
    const restOfLine = lines[i].replace(new RegExp(`(?:${lastNameLabel.source})\\s*[:\\s]*`, 'i'), '').trim();
    const fromSame = cleanNamePart(restOfLine);
    if (fromSame) return fromSame;
    if (i + 1 < lines.length) {
      const fromNext = cleanNamePart(lines[i + 1]);
      if (fromNext) return fromNext;
      const first = lines[i + 1].replace(NAME_TRAILING_GARBAGE, '').split(/\s+/)[0];
      if (first && first.length >= 2 && /^[A-Za-z\-']+$/.test(first)) return first;
    }
  }
  return null;
}

/**
 * Infer last name from full name string (e.g. "LastName, FirstName" or "FirstName MiddleName LastName").
 * @param {string} fullName - Full name as single string
 * @returns {string|null} Inferred last name or null
 */
function inferLastNameFromFullName(fullName) {
  if (!fullName || fullName.length < 3) return null;
  const s = fullName.trim();
  const commaIdx = s.indexOf(',');
  if (commaIdx > 0) {
    const beforeComma = s.substring(0, commaIdx).trim();
    if (beforeComma.length >= 2 && /^[A-Za-z\s\-'.]+$/.test(beforeComma)) return beforeComma;
  }
  const words = s.split(/\s+/).filter(w => w.length > 0);
  if (words.length >= 2) {
    const lastWord = words[words.length - 1];
    const secondLast = words.length >= 3 ? words[words.length - 2] : '';
    const compound = ['DE', 'DEL', 'LA', 'LAS', 'SAN', 'SANTA', 'VAN', 'VON'];
    if (compound.includes(secondLast.toUpperCase())) {
      return `${secondLast} ${lastWord}`.trim();
    }
    if (lastWord.length >= 2 && /^[A-Za-z\-']+$/.test(lastWord)) return lastWord;
  }
  return null;
}

/**
 * Parse Philippine National ID fields from raw OCR text
 * Handles both physical (label on one line, value on next) and digital (label: value on same line) layouts
 * @param {string} text - Raw OCR text from Document AI
 * @returns {Object} Extracted entities from text parsing
 */
function parseNationalIDFromText(text) {
  const entities = {};
  if (!text || text.length === 0) {
    return entities;
  }

  console.log("Parsing Philippine National ID from raw OCR text (physical & digital layout)...");

  // Keep original text with line breaks for multiline matching
  const lines = text.split(/\r?\n/).map(line => line.trim()).filter(line => line.length > 0);
  const fullText = text;
  const normalizedText = text.replace(/\s+/g, " ").trim();
  const upperText = normalizedText.toUpperCase();

  // Extract ID Number (PCN for National ID: format 1234-5678-9012-3456)
  const pcnMatch = fullText.match(/\b(\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4})\b/);
  if (pcnMatch) {
    entities.idNumber = pcnMatch[1].replace(/\s/g, "-");
    console.log(`  Extracted ID Number: ${entities.idNumber}`);
  }

  // --- Last Name: support physical (next line) and digital (same line "Last Name : VALUE") ---
  const lastNameLabels = /apelyido|aplevido|last\s+name|surname|family\s+name|apelyido\s*\/\s*last\s+name/i;
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (!lastNameLabels.test(line)) continue;

    // 1) Same-line "Label : Value" (digital ID)
    const sameLineVal = extractSameLineLabelValue(line, lastNameLabels);
    if (sameLineVal) {
      entities.lastName = sameLineVal;
      console.log(`  Extracted Last Name (same line): ${entities.lastName}`);
      break;
    }

    // 2) Value on next line (physical ID)
    if (i + 1 < lines.length) {
      const nextLine = lines[i + 1].trim();
      const cleaned = cleanNamePart(nextLine);
      if (cleaned) {
        entities.lastName = cleaned;
        console.log(`  Extracted Last Name (next line): ${entities.lastName}`);
        break;
      }
      // Fallback: take first token only if full line fails (e.g. "MAGSAYO STATISTICS")
      const firstWord = nextLine.replace(NAME_TRAILING_GARBAGE, '').split(/\s+/)[0];
      if (firstWord && firstWord.length >= 2 && /^[A-Za-z\-']+$/.test(firstWord)) {
        entities.lastName = firstWord;
        console.log(`  Extracted Last Name (first word): ${entities.lastName}`);
        break;
      }
    }
  }

  // --- First Name (Given Names): same-line and next-line (physical & digital) ---
  const firstNameLabels = /mga\s+pangalan|given\s+names?|first\s+name|pangalan/i;
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (!firstNameLabels.test(line)) continue;

    const sameLineVal = extractSameLineLabelValue(line, firstNameLabels);
    if (sameLineVal) {
      const cleaned = cleanOCRText(sameLineVal);
      if (cleaned && cleaned.length >= 2 && cleaned.length <= 50 && /^[A-Za-z\s\.\-']+(JR|SR|II|III|IV)?$/i.test(cleaned)) {
        entities.firstName = cleaned;
        console.log(`  Extracted First Name (same line): ${entities.firstName}`);
        break;
      }
    }
    if (i + 1 < lines.length) {
      let val = lines[i + 1].trim().replace(NAME_TRAILING_GARBAGE, '').trim();
      val = cleanOCRText(val);
      if (val && val.length >= 2 && val.length <= 50 && /^[A-Za-z\s\.\-']+(JR|SR|II|III|IV)?$/i.test(val)) {
        entities.firstName = val;
        console.log(`  Extracted First Name (next line): ${entities.firstName}`);
        break;
      }
    }
  }

  // --- Middle Name: same-line and next-line (physical & digital) ---
  const middleNameLabels = /gitnang\s+apelyido|middle\s+name|gitnang\s+apelyido\s*\/\s*middle\s+name/i;
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (!middleNameLabels.test(line)) continue;

    const sameLineVal = extractSameLineLabelValue(line, middleNameLabels);
    if (sameLineVal) {
      entities.middleName = sameLineVal;
      console.log(`  Extracted Middle Name (same line): ${entities.middleName}`);
      break;
    }
    if (i + 1 < lines.length) {
      const cleaned = cleanNamePart(lines[i + 1].trim());
      if (cleaned) {
        entities.middleName = cleaned;
        console.log(`  Extracted Middle Name (next line): ${entities.middleName}`);
        break;
      }
      const firstWord = lines[i + 1].trim().replace(NAME_TRAILING_GARBAGE, '').split(/\s+/)[0];
      if (firstWord && firstWord.length >= 2 && /^[A-Za-z\-']+$/.test(firstWord)) {
        entities.middleName = firstWord;
        console.log(`  Extracted Middle Name (first word): ${entities.middleName}`);
        break;
      }
    }
  }

  // Fallback: infer lastName from context when still missing (e.g. digital ID with odd layout)
  if (!entities.lastName) {
    const inferred = inferLastNameFromContext(fullText, lines);
    if (inferred) {
      entities.lastName = inferred;
      console.log(`  Extracted Last Name (context fallback): ${entities.lastName}`);
    }
  }

  // Build full name if we have parts
  if (entities.lastName || entities.firstName) {
    const nameParts = [];
    if (entities.lastName) nameParts.push(entities.lastName);
    if (entities.firstName) nameParts.push(entities.firstName);
    if (entities.middleName) nameParts.push(entities.middleName);
    entities.fullName = nameParts.join(" ");
    console.log(`  Extracted Full Name: ${entities.fullName}`);
  }

  // Fallback: infer lastName from fullName only when format is "LastName, FirstName" (e.g. from DL or other source)
  if (!entities.lastName && entities.fullName && entities.fullName.indexOf(',') > 0) {
    const inferred = inferLastNameFromFullName(entities.fullName);
    if (inferred) {
      entities.lastName = inferred;
      console.log(`  Extracted Last Name (from fullName): ${entities.lastName}`);
    }
  }

  /**
   * Validate if a string is a valid month name
   * @param {string} monthStr - Month string to validate
   * @returns {boolean} True if valid month name
   */
  function isValidMonth(monthStr) {
    const validMonths = [
      'JANUARY', 'FEBRUARY', 'MARCH', 'APRIL', 'MAY', 'JUNE',
      'JULY', 'AUGUST', 'SEPTEMBER', 'OCTOBER', 'NOVEMBER', 'DECEMBER',
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'SEPT', 'OCT', 'NOV', 'DEC'
    ];
    return validMonths.includes(monthStr.toUpperCase());
  }

  /**
   * Validate if extracted date components are reasonable
   * @param {string} month - Month string or number
   * @param {string} day - Day string
   * @param {string} year - Year string
   * @returns {boolean} True if date is valid
   */
  function isValidDate(month, day, year) {
    const yearNum = parseInt(year, 10);
    const dayNum = parseInt(day, 10);
    
    // Year should be between 1900 and current year + 1
    const currentYear = new Date().getFullYear();
    if (yearNum < 1900 || yearNum > currentYear + 1) {
      return false;
    }
    
    // Day should be between 1 and 31
    if (dayNum < 1 || dayNum > 31) {
      return false;
    }
    
    // If month is a number, should be 1-12
    const monthNum = parseInt(month, 10);
    if (!isNaN(monthNum)) {
      if (monthNum < 1 || monthNum > 12) {
        return false;
      }
    } else {
      // If month is text, should be valid month name
      if (!isValidMonth(month)) {
        return false;
      }
    }
    
    return true;
  }

  // Extract Date of Birth - National ID format: "Petsa ng Kapanganakan / Date of Birth" followed by value on next line
  const dobPattern = /(?:petsa\s+ng\s+kapanganakan|date\s+of\s+birth|dob)/i;
  for (let i = 0; i < lines.length; i++) {
    if (dobPattern.test(lines[i]) && i + 1 < lines.length) {
      let dobValue = lines[i + 1].trim();
      
      // Enhanced cleanup: remove PHL and other non-date text more aggressively
      // Remove PHL if it appears at the start, end, or as a standalone word
      dobValue = dobValue
        .replace(/^\s*PHL\s+/i, '') // Remove PHL at start
        .replace(/\s+PHL\s*$/i, '') // Remove PHL at end
        .replace(/\bPHL\b/gi, '') // Remove standalone PHL
        .replace(/\s+(STATISTICS|AUTHORITY|REPUBLIKA|PILIPINAS|PHILIPPINES|PHL|NATIONALITY|NACIONALIDAD).*$/i, '') // Remove trailing garbage
        .trim();
      
      // Additional cleanup: remove any text that's clearly not part of a date
      // Split by common separators and take the first part that looks like a date
      const dateParts = dobValue.split(/[,\s]+/);
      let potentialDate = '';
      
      // Look for the part that contains month name or date numbers
      for (const part of dateParts) {
        // Skip if it's clearly not a date component
        if (/^(PHL|STATISTICS|AUTHORITY|REPUBLIKA|PILIPINAS|PHILIPPINES|NATIONALITY|NACIONALIDAD)$/i.test(part)) {
          continue;
        }
        
        // If this part looks like it could be part of a date, include it
        if (/^[A-Z]{3,9}$/i.test(part) || /^\d{1,4}$/.test(part)) {
          if (potentialDate) potentialDate += ' ';
          potentialDate += part;
        } else if (/\d/.test(part)) {
          // Contains numbers, might be date
          if (potentialDate) potentialDate += ' ';
          potentialDate += part;
        }
      }
      
      if (potentialDate) {
        dobValue = potentialDate.trim();
      }
      
      // Now try to match date patterns with validation
      let extractedDate = null;
      
      // Pattern 1: "MARCH 092003" or "MARCH 09 2003" - month name, day, year
      let dobMatch = dobValue.match(/^([A-Z]{3,9})\s+(\d{1,2})\s*[,]?\s*(\d{4})$/i);
      if (dobMatch) {
        const month = dobMatch[1];
        const day = dobMatch[2];
        const year = dobMatch[3];
        
        // Validate month name and date components
        if (isValidMonth(month) && isValidDate(month, day, year)) {
          extractedDate = `${month} ${day.padStart(2, '0')}, ${year}`;
        }
      }
      
      // Pattern 2: "MARCH 092003" - month, space, 2-digit day, 4-digit year (no separator between day and year)
      if (!extractedDate) {
        dobMatch = dobValue.match(/^([A-Z]{3,9})\s+(\d{2})(\d{4})$/i);
        if (dobMatch) {
          const month = dobMatch[1];
          const day = dobMatch[2];
          const year = dobMatch[3];
          
          if (isValidMonth(month) && isValidDate(month, day, year)) {
            extractedDate = `${month} ${day}, ${year}`;
          }
        }
      }
      
      // Pattern 3: Numeric format "03/09/2003" or "03-09-2003" (MM/DD/YYYY or DD/MM/YYYY)
      if (!extractedDate) {
        dobMatch = dobValue.match(/^(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{2,4})$/);
        if (dobMatch) {
          const part1 = dobMatch[1];
          const part2 = dobMatch[2];
          const year = dobMatch[3].length === 2 ? `20${dobMatch[3]}` : dobMatch[3];
          
          // Try MM/DD/YYYY first
          if (isValidDate(part1, part2, year)) {
            extractedDate = `${part1.padStart(2, '0')}/${part2.padStart(2, '0')}/${year}`;
          } 
          // Try DD/MM/YYYY if MM/DD/YYYY doesn't work
          else if (isValidDate(part2, part1, year)) {
            extractedDate = `${part2.padStart(2, '0')}/${part1.padStart(2, '0')}/${year}`;
          }
        }
      }
      
      // Pattern 4: "YYYY/MM/DD" format
      if (!extractedDate) {
        dobMatch = dobValue.match(/^(\d{4})[\/\-](\d{1,2})[\/\-](\d{1,2})$/);
        if (dobMatch) {
          const year = dobMatch[1];
          const month = dobMatch[2];
          const day = dobMatch[3];
          
          if (isValidDate(month, day, year)) {
            extractedDate = `${month.padStart(2, '0')}/${day.padStart(2, '0')}/${year}`;
          }
        }
      }
      
      // Only set dateOfBirth if we found a valid date
      if (extractedDate) {
        entities.dateOfBirth = extractedDate;
        console.log(`  Extracted Date of Birth: ${entities.dateOfBirth}`);
      } else {
        console.log(`  ⚠️ Could not extract valid Date of Birth from: "${dobValue}"`);
        // Try to find date pattern anywhere in the original line as fallback
        const fallbackMatch = lines[i + 1].match(/([A-Z]{3,9})\s+(\d{1,2})\s*[,]?\s*(\d{4})/i);
        if (fallbackMatch) {
          const month = fallbackMatch[1];
          const day = fallbackMatch[2];
          const year = fallbackMatch[3];
          if (isValidMonth(month) && isValidDate(month, day, year)) {
            entities.dateOfBirth = `${month} ${day.padStart(2, '0')}, ${year}`;
            console.log(`  Extracted Date of Birth (fallback): ${entities.dateOfBirth}`);
          }
        }
      }
      break;
    }
  }

  // Fallback: If Date of Birth wasn't found via label, search for date patterns in the text
  // but only if it's near date-related keywords and not near "PHL" or nationality fields
  if (!entities.dateOfBirth) {
    console.log("  Attempting fallback Date of Birth extraction from full text...");
    
    // Look for date patterns that appear after date-related keywords
    const dateContextPattern = /(?:petsa|date|birth|kapanganakan|dob)[\s:]*([A-Z]{3,9})\s+(\d{1,2})\s*[,]?\s*(\d{4})/i;
    const contextMatch = fullText.match(dateContextPattern);
    if (contextMatch) {
      const month = contextMatch[1];
      const day = contextMatch[2];
      const year = contextMatch[3];
      
      // Check that this match is NOT near "PHL" or nationality indicators
      const matchIndex = contextMatch.index;
      const beforeMatch = fullText.substring(Math.max(0, matchIndex - 50), matchIndex);
      const afterMatch = fullText.substring(matchIndex + contextMatch[0].length, Math.min(fullText.length, matchIndex + contextMatch[0].length + 50));
      const contextText = (beforeMatch + afterMatch).toUpperCase();
      
      // Skip if "PHL" or nationality appears very close to the match
      if (!/PHL|NATIONALITY|NACIONALIDAD/.test(contextText) && isValidMonth(month) && isValidDate(month, day, year)) {
        entities.dateOfBirth = `${month} ${day.padStart(2, '0')}, ${year}`;
        console.log(`  Extracted Date of Birth (context fallback): ${entities.dateOfBirth}`);
      }
    }
  }

  // Extract Address - National ID format: Look for address pattern starting with PUROK, BARANGAY, etc.
  const addressStartPattern = /\b(PUROK|BARANGAY|BRGY|STREET|AVE|AVENUE|ROAD|RD|SITIO|ZONE)\s+\d+/i;
  let addressStartIndex = -1;
  
  // Find where address starts
  for (let i = 0; i < lines.length; i++) {
    if (addressStartPattern.test(lines[i])) {
      addressStartIndex = i;
      break;
    }
  }
  
  if (addressStartIndex >= 0) {
    // Collect address lines until we find "PHILIPPINES" followed by a zip code
    const addressParts = [];
    let foundPhilippines = false;
    
    for (let j = addressStartIndex; j < lines.length; j++) {
      const line = lines[j].trim();
      if (!line) break;
      
      // Check if this line contains "PHILIPPINES" and a zip code
      if (/PHILIPPINES/i.test(line)) {
        // Extract up to "PHILIPPINES" and zip code
        const philippinesMatch = line.match(/(.+?PHILIPPINES[,\s]*\d{4}?)/i);
        if (philippinesMatch) {
          addressParts.push(philippinesMatch[1].trim());
        } else {
          addressParts.push(line);
        }
        foundPhilippines = true;
        break;
      }
      
      // Stop if we hit another field label (but allow continuation if we're building address)
      if (j > addressStartIndex && /(?:pangalan|apelyido|petsa|date|birth|dob|id\s+number|license|republica|philippine\s+identification)/i.test(line)) {
        break;
      }
      
      addressParts.push(line);
    }
    
    if (addressParts.length > 0) {
      entities.address = addressParts.join(" ").trim();
      // Clean up: ensure we stop at PHILIPPINES and zip code
      const finalAddressMatch = entities.address.match(/(.+?PHILIPPINES[,\s]*\d{4}?)/i);
      if (finalAddressMatch) {
        entities.address = finalAddressMatch[1].trim();
      }
      // Remove any trailing garbage (like "PHL" or repeated text)
      entities.address = entities.address
        .replace(/\s+(PHL|REPUBLIKA|STATISTICS|AUTHORITY|ESTATIS|TISTICSA|AUTHORIT).*$/i, '')
        .trim();
      
      // Additional cleanup: remove background patterns but preserve address structure
      // Only clean if address seems too long or contains obvious garbage
      if (entities.address.length > 200 || /(STATISTICS|AUTHORITY|ESTATIS|TISTICSA)/i.test(entities.address)) {
        entities.address = cleanOCRText(entities.address);
      }
      
      console.log(`  Extracted Address: ${entities.address}`);
    }
  }

  // Extract Blood Type (format: A+, O+, B-, AB+, etc.)
  const bloodTypeMatch = fullText.match(/\b([ABO]{1,2}[+\-])\b/i);
  if (bloodTypeMatch) {
    entities.bloodType = bloodTypeMatch[1].toUpperCase();
    console.log(`  Extracted Blood Type: ${entities.bloodType}`);
  }

  // Extract Sex/Gender (National ID format)
  const genderMatch = upperText.match(/(?:SEX|GENDER|KASARIAN)[\s:]*([MF]ALE?|[MF])/i);
  if (genderMatch) {
    entities.gender = genderMatch[1].charAt(0).toUpperCase();
    console.log(`  Extracted Gender: ${entities.gender}`);
  }

  console.log(`Parsed ${Object.keys(entities).length} fields from National ID OCR text`);
  return entities;
}

/**
 * Parse Philippine Driver's License fields from raw OCR text
 * Handles label-value format where labels are followed by colons and values
 * @param {string} text - Raw OCR text from Document AI
 * @returns {Object} Extracted entities from text parsing
 */
function parseDriversLicenseFromText(text, hints = {}) {
  const entities = {};
  const { firstNameHint, lastNameHint, middleNameHint } = hints;
  
  if (!text || text.length === 0) {
    return entities;
  }

  console.log("Parsing Philippine Driver's License from raw OCR text...");

  // Clean text for better matching
  const normalizedText = text.replace(/\s+/g, " ").trim();
  const upperText = normalizedText.toUpperCase();
  const lines = text.split(/\r?\n/).map(line => line.trim()).filter(line => line.length > 0);

  // Pattern 1: Search for common labels followed by the number (permissive spacing)
  const licenseLabelPattern = /(?:license\s+no\.?|license\s+number|licence\s+no\.?|license\s+no)[\s:]*([A-Z][0-9A-Z\s.-]{8,15})/i;
  let licenseMatch = normalizedText.match(licenseLabelPattern);
  
  // Pattern 2: Standalone format search (Letter + standard digit segments)
  // Standard PH License: [Letter]NN-NN-NNNNNN -> Total 11 chars
  if (!licenseMatch) {
    const standalonePattern = /\b([A-Z]\d{2}[^0-9A-Z]*\d{2}[^0-9A-Z]*\d{6})\b/i;
    licenseMatch = normalizedText.match(standalonePattern);
  }

  // Pattern 3: Fuzzy standalone (allows for missing leading zeros, etc.)
  if (!licenseMatch) {
    const standaloneFuzzy = /\b([A-Z]\d{1,3}[^0-9A-Z]*\d{1,3}[^0-9A-Z]*\d{5,8})\b/i;
    licenseMatch = normalizedText.match(standaloneFuzzy);
  }

  if (licenseMatch) {
    // Clean to standard format: LETTER-DIGITS-DIGITS-DIGITS
    let raw = licenseMatch[1].replace(/[^A-Z0-9]/g, "");
    
    // If we have more than 11 chars, it might have grabbed trailing junk
    // Priority: Try to find exactly 11 chars starting with a letter
    if (raw.length > 11) {
       const subMatch = raw.match(/^[A-Z]\d{10}/);
       if (subMatch) raw = subMatch[0];
    }

    if (raw.length >= 9) {
      const letter = raw[0];
      const rest = raw.substring(1);
      // Re-insert dashes for standard format only if we have exactly 10 digits left
      if (rest.length === 10) {
        entities.licenseNumber = `${letter}${rest.substring(0, 2)}-${rest.substring(2, 4)}-${rest.substring(4)}`;
      } else {
        entities.licenseNumber = raw;
      }
      console.log(`  Extracted License Number (clean): ${entities.licenseNumber}`);
    }
  }

  // --- NAME EXTRACTION ---
  
  // Strategy 0: GUIDED EXTRACTION (If hints are provided)
  if (firstNameHint && lastNameHint) {
    const upperFirst = firstNameHint.toUpperCase().trim();
    const upperLast = lastNameHint.toUpperCase().trim();
    const upperMiddle = (middleNameHint || '').toUpperCase().trim();
    
    // Search for combination in any order
    if (upperText.includes(upperLast) && upperText.includes(upperFirst)) {
      entities.lastName = upperLast;
      entities.firstName = upperFirst;
      if (upperMiddle && upperText.includes(upperMiddle)) {
        entities.middleName = upperMiddle;
      }
      console.log(`  GUIDED Name Extracted - Last: ${entities.lastName}, First: ${entities.firstName}, Middle: ${entities.middleName || 'N/A'}`);
    }
  }

  // Strategy 1: Driver's License format: "Last Name. First Name. Middle Name:" followed by "FACTURAN, RIO AMBALONG"
  if (!entities.lastName) {
    for (let i = 0; i < lines.length; i++) {
      if (/(?:last\s+name\.?\s+first\s+name\.?\s+middle\s+name)/i.test(lines[i])) {
        // Check if value is on same line after colon
        const sameLineMatch = lines[i].match(/(?:last\s+name\.?\s+first\s+name\.?\s+middle\s+name)[\s:]+([A-Z]{2,}),\s*([A-Z\s]{2,})\s+([A-Z]{2,})/i);
        if (sameLineMatch) {
          entities.lastName = sameLineMatch[1].trim();
          const firstMiddle = sameLineMatch[2].trim().split(/\s+/);
          entities.firstName = firstMiddle[0] || "";
          entities.middleName = firstMiddle.slice(1).join(" ") || sameLineMatch[3].trim();
          console.log(`  Extracted DL Name (same line) - Last: ${entities.lastName}, First: ${entities.firstName}, Middle: ${entities.middleName}`);
          break;
        } else if (i + 1 < lines.length) {
          // Value is on next line: "FACTURAN, RIO AMBALONG"
          const nextLine = lines[i + 1].trim();
          const nameMatch = nextLine.match(/([A-Z]{2,}),\s*([A-Z\s]{2,})\s+([A-Z]{2,})/);
          if (nameMatch) {
            entities.lastName = nameMatch[1].trim();
            const firstMiddle = nameMatch[2].trim().split(/\s+/);
            entities.firstName = firstMiddle[0] || "";
            entities.middleName = firstMiddle.slice(1).join(" ") || nameMatch[3].trim();
            console.log(`  Extracted DL Name (next line) - Last: ${entities.lastName}, First: ${entities.firstName}, Middle: ${entities.middleName}`);
            break;
          }
        }
      }
    }
  }
  
  // Fallback: Look for pattern "LASTNAME, FIRSTNAME MIDDLENAME" anywhere in text
  if (!entities.lastName) {
    // More permissive name pattern for DL: Allows for variations in spacing and optional middle name
    const nameCommaPattern = /\b([A-Z]{2,}(?:\s+[A-Z]{2,})?),\s*([A-Z\s]{2,})\b/;
    const nameCommaMatch = fullText.match(nameCommaPattern);
    if (nameCommaMatch && !/(?:REPUBLIC|PHILIPPINES|DEPARTMENT|TRANSPORTATION|OFFICE|LICENSE|ASSISTANT|SECRETARY)/i.test(nameCommaMatch[0])) {
      entities.lastName = nameCommaMatch[1].trim();
      const firstMiddle = nameCommaMatch[2].trim().split(/\s+/);
      entities.firstName = firstMiddle[0] || "";
      if (firstMiddle.length > 1) {
        entities.middleName = firstMiddle.slice(1).join(" ");
      }
      console.log(`  Extracted DL Name (fallback) - Last: ${entities.lastName}, First: ${entities.firstName}, Middle: ${entities.middleName || 'N/A'}`);
    }
  }

  // Build full name if we have parts
  if (entities.lastName || entities.firstName) {
    const nameParts = [];
    if (entities.lastName) nameParts.push(entities.lastName);
    if (entities.firstName) nameParts.push(entities.firstName);
    if (entities.middleName) nameParts.push(entities.middleName);
    entities.fullName = nameParts.join(" ");
    console.log(`  Extracted Full Name: ${entities.fullName}`);
  }

  // Extract Date of Birth - Driver's License format: "Date of Birth:" followed by "2003/05/24" (YYYY/MM/DD)
  const dlDobPattern = /(?:date\s+of\s+birth|dob)[\s:]*(\d{4}[\/\-]\d{1,2}[\/\-]\d{1,2})/i;
  const dlDobMatch = text.match(dlDobPattern);
  if (dlDobMatch) {
    const dobValue = dlDobMatch[1];
    // Convert YYYY/MM/DD to readable format
    const dobParts = dobValue.split(/[\/\-]/);
    if (dobParts.length === 3) {
      const year = dobParts[0];
      const month = dobParts[1].padStart(2, '0');
      const day = dobParts[2].padStart(2, '0');
      entities.dateOfBirth = `${month}/${day}/${year}`;
      console.log(`  Extracted DL Date of Birth: ${entities.dateOfBirth}`);
    }
  }

  // Fallback: search for YYYY/MM/DD pattern anywhere if still missing
  if (!entities.dateOfBirth) {
    const fallbackDobPattern = /\b(\d{4}[\/\-]\d{2}[\/\-]\d{2})\b/;
    const fallbackMatch = text.match(fallbackDobPattern);
    if (fallbackMatch) {
      const dobValue = fallbackMatch[1];
      const dobParts = dobValue.split(/[\/\-]/);
      const year = dobParts[0];
      const month = dobParts[1].padStart(2, '0');
      const day = dobParts[2].padStart(2, '0');
      entities.dateOfBirth = `${month}/${day}/${year}`;
      console.log(`  Extracted DL Date of Birth (fallback search): ${entities.dateOfBirth}`);
    }
  }

  // Extract Address - Driver's License format: "Address:" followed by value on same or next line
  for (let i = 0; i < lines.length; i++) {
    if (/(?:address)[\s:]/i.test(lines[i])) {
      // Check if value is on same line after colon
      const sameLineMatch = lines[i].match(/(?:address)[\s:]+(.+)/i);
      if (sameLineMatch) {
        let addressValue = sameLineMatch[1].trim();
        // Clean up: stop at next field
        addressValue = addressValue
          .replace(/\s+(LICENSE|EXPIRATION|AGENCY|EYES|CONDITIONS|DL\s+CODES|WEIGHT|HEIGHT|NATIONALITY|SEX|DATE|BIRTH).*$/i, '')
          .trim();
        if (addressValue && addressValue.length > 5) {
          entities.address = addressValue;
          console.log(`  Extracted DL Address: ${entities.address}`);
          break;
        }
      } else if (i + 1 < lines.length) {
        // Value is on next line(s)
        const addressParts = [];
        let j = i + 1;
        while (j < lines.length && j < i + 3) { // Max 2 lines for address
          const line = lines[j].trim();
          if (!line) break;
          // Stop if we hit another field label
          if (/(?:LICENSE|EXPIRATION|AGENCY|EYES|CONDITIONS|DL\s+CODES|WEIGHT|HEIGHT|NATIONALITY|SEX|DATE|BIRTH)/i.test(line)) {
            break;
          }
          addressParts.push(line);
          j++;
        }
        if (addressParts.length > 0) {
          entities.address = addressParts.join(" ").trim();
          console.log(`  Extracted DL Address: ${entities.address}`);
          break;
        }
      }
    }
  }

  // Extract Nationality
  const nationalityPattern = /(?:nationality)[\s:]+([A-Z]{2,4})\b/i;
  const nationalityMatch = fullText.match(nationalityPattern);
  if (nationalityMatch) {
    entities.nationality = nationalityMatch[1].trim();
    console.log(`  Extracted Nationality: ${entities.nationality}`);
  }

  // Extract Sex/Gender (Driver's License format)
  const sexPattern = /(?:sex)[\s:]+([MF])\b/i;
  const sexMatch = fullText.match(fullText);
  if (sexMatch) {
    entities.gender = sexMatch[1].toUpperCase();
    console.log(`  Extracted Sex: ${entities.gender}`);
  }

  // Extract Weight
  const weightPattern = /(?:weight\s*\(?\s*kg\s*\)?)[\s:]+(\d+)\b/i;
  const weightMatch = fullText.match(weightPattern);
  if (weightMatch) {
    entities.weight = weightMatch[1].trim();
    console.log(`  Extracted Weight: ${entities.weight} kg`);
  }

  // Extract Height
  const heightPattern = /(?:height\s*\(?\s*m\s*\)?)[\s:]+(\d+\.?\d*)\b/i;
  const heightMatch = fullText.match(heightPattern);
  if (heightMatch) {
    entities.height = heightMatch[1].trim();
    console.log(`  Extracted Height: ${entities.height} m`);
  }

  // Extract Expiration Date
  const expiryPattern = /(?:expiration\s+date|expiry\s+date)[\s:]+(\d{4}[\/\-]\d{1,2}[\/\-]\d{1,2})\b/i;
  const expiryMatch = fullText.match(expiryPattern);
  if (expiryMatch) {
    const expiryValue = expiryMatch[1];
    const expiryParts = expiryValue.split(/[\/\-]/);
    if (expiryParts.length === 3) {
      const year = expiryParts[0];
      const month = expiryParts[1].padStart(2, '0');
      const day = expiryParts[2].padStart(2, '0');
      entities.expiryDate = `${month}/${day}/${year}`;
      console.log(`  Extracted Expiration Date: ${entities.expiryDate}`);
    }
  }

  // Extract Agency Code
  const agencyPattern = /(?:agency\s+code)[\s:]+([A-Z]\d{2})\b/i;
  const agencyMatch = fullText.match(agencyPattern);
  if (agencyMatch) {
    entities.agencyCode = agencyMatch[1].trim();
    console.log(`  Extracted Agency Code: ${entities.agencyCode}`);
  }

  // Extract Eyes Color
  const eyesPattern = /(?:eyes?\s+color|eye\s+color)[\s:]+([A-Z]+)\b/i;
  const eyesMatch = fullText.match(eyesPattern);
  if (eyesMatch) {
    entities.eyesColor = eyesMatch[1].trim();
    console.log(`  Extracted Eyes Color: ${entities.eyesColor}`);
  }

  // Extract Conditions
  const conditionsPattern = /(?:conditions?)[\s:]+([A-Z\s,]+?)(?:\s+(?:dl\s+codes|license|expiration|agency|eyes))/i;
  const conditionsMatch = fullText.match(conditionsPattern);
  if (conditionsMatch) {
    entities.conditions = conditionsMatch[1].trim();
    console.log(`  Extracted Conditions: ${entities.conditions}`);
  }

  // Extract DL Codes
  const dlCodesPattern = /(?:dl\s+codes?)[\s:]+([A-Z0-9,\s]+?)(?:\s|$)/i;
  const dlCodesMatch = fullText.match(dlCodesPattern);
  if (dlCodesMatch) {
    entities.dlCodes = dlCodesMatch[1].trim();
    console.log(`  Extracted DL Codes: ${entities.dlCodes}`);
  }

  console.log(`Parsed ${Object.keys(entities).length} fields from Driver's License OCR text`);
  return entities;
}

/**
 * Parse Philippine ID fields from raw OCR text using regex patterns
 * Routes to appropriate parser based on document type detection
 * @param {string} text - Raw OCR text from Document AI
 * @returns {Object} Extracted entities from text parsing
 */
function parsePhilippineIDFromText(text, hints = {}) {
  if (!text || text.length === 0) {
    return {};
  }

  // Detect document type first
  const documentType = detectDocumentType(text);
  
  // Route to appropriate parser
  let entities = {};
  if (documentType === "drivers_license") {
    entities = parseDriversLicenseFromText(text, hints);
  } else {
    entities = parseNationalIDFromText(text, hints);
  }
  return entities;
}

/**
 * Extract entities from Document AI response
 * @param {Object} document - Document AI response document
 * @param {boolean} isDocumentOCR - Whether this is a Document OCR processor
 * @returns {Object} Extracted entities mapped to standardized names
 */
function extractEntities(document, isDocumentOCR = false, { firstNameHint, lastNameHint, middleNameHint } = {}) {
  const entities = {};
  let documentType = null;
  const extractedText = document.text || "";

  // For Document OCR, parse from raw text since there are no entities
  if (isDocumentOCR || !document.entities || document.entities.length === 0) {
    if (isDocumentOCR) {
      console.log("Using Document OCR - parsing from raw text");
    } else {
      console.log("No entities found in document - attempting text parsing as fallback");
    }
    
    const parsedEntities = parsePhilippineIDFromText(extractedText, { firstNameHint, lastNameHint, middleNameHint });
    Object.assign(entities, parsedEntities);
    
    // Infer document type from parsed entities
    if (entities.licenseNumber) {
      documentType = "Driver's License";
    } else if (entities.idNumber) {
      documentType = "National ID";
    } else {
      documentType = "Government ID";
    }
    
    return { entities, documentType };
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
  // Check for Driver's License specific fields
  if (entities.licenseNumber || entities.licenseClass || entities.agencyCode || entities.dlCodes || entities.eyesColor || entities.expiryDate) {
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
 * Validate license number format (Philippine Driver's License)
 * @param {string} licenseNumber - License number to validate
 * @returns {boolean} True if format is valid
 */
function isValidLicenseNumberFormat(licenseNumber) {
  if (!licenseNumber) return false;
  // Pattern: K12-25-002649 or N01-12-345678 (Agency code format)
  const licensePattern = /^[A-Z]\d{2}[- ]?\d{2}[- ]?\d{6}$/;
  return licensePattern.test(licenseNumber.replace(/\s/g, ''));
}

/**
 * Validate PCN number format (Philippine National ID)
 * @param {string} pcn - PCN number to validate
 * @returns {boolean} True if format is valid
 */
function isValidPCNFormat(pcn) {
  if (!pcn) return false;
  // Pattern: 1234-5678-9012-3456 (16 digits with dashes)
  const pcnPattern = /^\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}$/;
  return pcnPattern.test(pcn.replace(/\s/g, ''));
}

/**
 * Validate date format
 * @param {string} dateStr - Date string to validate
 * @returns {boolean} True if date format is valid
 */
function isValidDateFormat(dateStr) {
  if (!dateStr) return false;
  // Check for common date patterns
  const datePatterns = [
    /^\d{4}[\/\-]\d{1,2}[\/\-]\d{1,2}$/, // YYYY/MM/DD
    /^\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4}$/, // MM/DD/YYYY or DD/MM/YYYY
    /^[A-Z]{3,9}\s+\d{1,2},?\s+\d{4}$/i, // MARCH 09, 2003
  ];
  return datePatterns.some(pattern => pattern.test(dateStr));
}

/**
 * Calculate enhanced confidence based on document type, field extraction, and validation
 * @param {Object} entities - Extracted entities
 * @param {string} documentType - Detected document type
 * @param {string} rawText - Raw OCR text for quality assessment
 * @returns {number} Enhanced confidence score (0.0 to 1.0)
 */
function calculateEnhancedConfidence(entities, documentType, rawText) {
  const isDriverLicense = documentType && (
    documentType.toLowerCase().includes('license') || 
    documentType.toLowerCase().includes('driver')
  );
  const isNationalID = documentType && (
    documentType.toLowerCase().includes('national') || 
    documentType.toLowerCase().includes('id')
  );

  // Define key fields based on document type
  let keyFields = [];
  let bonusFields = [];
  
  if (isDriverLicense) {
    // Driver's License key fields
    keyFields = ['fullName', 'licenseNumber', 'dateOfBirth', 'address'];
    bonusFields = ['nationality', 'gender', 'expiryDate', 'agencyCode', 'eyesColor', 'dlCodes', 'weight', 'height'];
  } else if (isNationalID) {
    // National ID key fields
    keyFields = ['fullName', 'idNumber', 'dateOfBirth', 'address'];
    bonusFields = ['nationality', 'gender', 'bloodType', 'placeOfBirth'];
  } else {
    // Generic/unknown document type - use common fields
    keyFields = ['fullName', 'dateOfBirth', 'address'];
    bonusFields = ['idNumber', 'licenseNumber', 'nationality', 'gender'];
  }

  // Calculate base confidence from key fields
  const extractedKeyFields = keyFields.filter(field => entities[field] && entities[field].toString().trim().length > 0);
  let baseConfidence = extractedKeyFields.length / keyFields.length;

  // Boost confidence based on field format validation
  let validationBonus = 0;
  const maxValidationBonus = 0.15; // Up to 15% bonus
  
  if (isDriverLicense && entities.licenseNumber) {
    if (isValidLicenseNumberFormat(entities.licenseNumber)) {
      validationBonus += 0.05; // 5% for valid license number format
    }
  } else if (isNationalID && entities.idNumber) {
    if (isValidPCNFormat(entities.idNumber)) {
      validationBonus += 0.05; // 5% for valid PCN format
    }
  }

  // Date format validation bonus
  if (entities.dateOfBirth && isValidDateFormat(entities.dateOfBirth)) {
    validationBonus += 0.05; // 5% for valid date format
  }

  // Name validation bonus (should contain letters and reasonable length)
  if (entities.fullName) {
    const nameStr = entities.fullName.toString().trim();
    if (nameStr.length >= 3 && nameStr.length <= 100 && /^[A-Z\s,\.\-]+$/i.test(nameStr)) {
      validationBonus += 0.05; // 5% for valid name format
    }
  }

  // Address validation bonus (should be reasonable length)
  if (entities.address) {
    const addressStr = entities.address.toString().trim();
    if (addressStr.length >= 10 && addressStr.length <= 300) {
      validationBonus += 0.02; // 2% for reasonable address length
    }
  }

  // Bonus for additional fields extracted
  const extractedBonusFields = bonusFields.filter(field => entities[field] && entities[field].toString().trim().length > 0);
  const bonusFieldScore = Math.min(extractedBonusFields.length * 0.02, 0.10); // Up to 10% for bonus fields

  // Text quality assessment (filter out noise)
  let textQualityBonus = 0;
  if (rawText) {
    const textLength = rawText.length;
    // Good text length indicates successful extraction
    if (textLength >= 100 && textLength <= 2000) {
      textQualityBonus = 0.03; // 3% for good text quality
    }
    
    // Penalty for excessive background noise (repeated words)
    const upperText = rawText.toUpperCase();
    const noiseWords = ['STATISTICS', 'AUTHORITY', 'REPUBLIKA', 'PILIPINAS', 'PHILIPPINES', 'PHL'];
    const noiseCount = noiseWords.reduce((count, word) => {
      const matches = upperText.match(new RegExp(word, 'g'));
      return count + (matches ? matches.length : 0);
    }, 0);
    
    // If noise appears more than 5 times, it's likely background
    if (noiseCount > 5) {
      textQualityBonus = Math.max(0, textQualityBonus - 0.02); // Small penalty
    }
  }

  // Calculate final confidence
  let finalConfidence = baseConfidence + validationBonus + bonusFieldScore + textQualityBonus;
  
  // Ensure confidence is within bounds
  finalConfidence = Math.min(1.0, Math.max(0.0, finalConfidence));
  
  // Minimum confidence boost if we have at least some key fields
  if (extractedKeyFields.length >= 2 && finalConfidence < 0.65) {
    finalConfidence = 0.65; // Minimum 65% if we have 2+ key fields
  }

  // Log confidence calculation details for debugging
  console.log(`Enhanced confidence calculation for ${documentType}:`);
  console.log(`  Base: ${(baseConfidence * 100).toFixed(1)}% (${extractedKeyFields.length}/${keyFields.length} key fields)`);
  console.log(`  Validation bonus: +${(validationBonus * 100).toFixed(1)}%`);
  console.log(`  Bonus fields: +${(bonusFieldScore * 100).toFixed(1)}% (${extractedBonusFields.length} fields)`);
  console.log(`  Text quality: +${(textQualityBonus * 100).toFixed(1)}%`);
  console.log(`  Final: ${(finalConfidence * 100).toFixed(1)}%`);

  return finalConfidence;
}

/**
 * Process document using Google Document AI
 * Uses Document OCR for extraction
 * 
 * @param {string} imageBase64 - Base64 encoded image
 * @param {Object} config - Configuration object
 * @returns {Promise<Object>} Processed document data
 */
async function processDocument(imageBase64, config, hints = {}) {
  try {
    // Validate configuration
    validateConfig(config);
    
    // Convert base64 to Buffer
    const imageBuffer = Buffer.from(imageBase64, 'base64');
    
    console.log(`Processing document using Document AI (OCR only)...`);
    
    // Call Document AI API
    const document = await callDocumentAI(imageBuffer, config);
    
    // Initial config check
    const ocrProcessorName = buildProcessorName(config);
    const isDocumentOCR = config.version && config.version.toLowerCase().includes("ocr");

    const ocrRequest = {
      name: ocrProcessorName,
      rawDocument: {
        content: imageBase64,
        mimeType: "image/jpeg",
      },
    };

    // Add processOptions only for Custom Extractors (not Document OCR)
    if (!isDocumentOCR) {
      ocrRequest.processOptions = {
        ocrConfig: {
          enableImageQualityScores: true,
          enableNativePdfParsing: false,
          computeStyleInfo: false
        }
      };
    }

    console.log("Step 1: Extracting data with Document OCR...");
    console.log(`OCR Processor: ${ocrProcessorName}`);

    // Process with Document OCR for extraction
    const [ocrResult] = await client.processDocument(ocrRequest);
    const ocrDocument = ocrResult.document;

    if (!ocrDocument) {
      throw new Error("No document returned from Document OCR");
    }

    console.log("Document OCR extraction completed");

    // Extract raw text and entities from OCR
    const extractedText = ocrDocument.text || "";
    console.log(`Extracted text length: ${extractedText.length} characters`);

    // Extract entities (pass isDocumentOCR flag for proper handling)
    const { entities, documentType: detectedType } = extractEntities(ocrDocument, isDocumentOCR, hints);

    // Infer document type if not set
    if (!entities.documentType) {
      entities.documentType = inferDocumentType(entities);
    }

    // Calculate extraction confidence using enhanced method
    let extractionConfidence = 0;
    const finalDocumentType = entities.documentType || detectedType || "unknown";
    
    if (isDocumentOCR || !ocrDocument.entities || ocrDocument.entities.length === 0) {
      // For Document OCR, use enhanced confidence calculation
      extractionConfidence = calculateEnhancedConfidence(entities, finalDocumentType, extractedText);
    } else {
      // For Custom Extractors, use average confidence but still apply enhancements
      const baseConfidence = calculateAverageConfidence(ocrDocument.entities);
      // Apply enhancement boost (scaled down since base is already from AI)
      const enhancement = calculateEnhancedConfidence(entities, finalDocumentType, extractedText);
      // Blend: 70% base confidence, 30% enhancement
      extractionConfidence = (baseConfidence * 0.7) + (enhancement * 0.3);
    }

    console.log(`Final extraction confidence: ${(extractionConfidence * 100).toFixed(1)}%`);

    // Build response with extraction results
    const response = {
      success: true,
      text: extractedText,
      entities,
      confidence: extractionConfidence, // Extraction confidence from OCR
      documentType: entities.documentType || detectedType || "unknown",
      processorUsed: config.processorId,
      timestamp: new Date().toISOString(),
    };

    return response;
  } catch (error) {
    console.error("Document AI processing error:", error);
    throw error; // Re-throw to be handled by caller
  }
}

/**
 * Direct call to Document AI API
 * @param {Buffer} imageBuffer - Image data
 * @param {Object} config - Document AI configuration
 * @returns {Promise<Object>} API response document
 */
async function callDocumentAI(imageBuffer, config) {
  const processorName = buildProcessorName(config);
  
  const request = {
    name: processorName,
    rawDocument: {
      content: imageBuffer.toString("base64"),
      mimeType: "image/jpeg",
    },
  };

  const [result] = await client.processDocument(request);
  return result.document;
}

module.exports = {
  processDocument,
  philippineIDSchema,
  fieldMapping,
};
