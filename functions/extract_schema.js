const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Update this name to match your actual file
const SERVICE_ACCOUNT_FILE = 'serbisu-d3fef-firebase-adminsdk-fbsvc-c68e23588e.json';
const SERVICE_ACCOUNT_PATH = path.join(__dirname, SERVICE_ACCOUNT_FILE);

if (fs.existsSync(SERVICE_ACCOUNT_PATH)) {
    const serviceAccount = require(SERVICE_ACCOUNT_PATH);
    admin.initializeApp({
        credential: admin.credential.cert(serviceAccount),
        projectId: 'serbisu-d3fef'
    });
    console.log(`✅ Authenticated using ${SERVICE_ACCOUNT_FILE}`);
} else {
    console.error(`❌ Error: ${SERVICE_ACCOUNT_FILE} not found in the functions folder.`);
    process.exit(1);
}

const db = admin.firestore();

async function getSubcollections(docRef, indent = '') {
    const subcollections = await docRef.listCollections();
    const result = {};
    for (const col of subcollections) {
        console.log(`${indent}Schema for subcollection: ${col.id}`);
        result[col.id] = await getCollectionSchema(col, indent + '  ');
    }
    return result;
}

async function getCollectionSchema(collectionRef, indent = '') {
    const snapshot = await collectionRef.limit(10).get();
    const schema = {
        fields: {},
        subcollections: {}
    };

    if (snapshot.empty) {
        console.log(`${indent}Collection ${collectionRef.id} is empty.`);
        return schema;
    }

    // Infer types from up to 10 documents
    snapshot.forEach(doc => {
        const data = doc.data();
        for (const [key, value] of Object.entries(data)) {
            let type = typeof value;
            if (value === null) type = 'null';
            else if (Array.isArray(value)) type = 'array';
            else if (value instanceof admin.firestore.Timestamp) type = 'timestamp';
            else if (value instanceof admin.firestore.GeoPoint) type = 'geopoint';
            else if (value instanceof admin.firestore.DocumentReference) type = 'reference';
            else if (type === 'object') type = 'map';

            if (!schema.fields[key]) {
                schema.fields[key] = new Set();
            }
            schema.fields[key].add(type);
        }
    });

    // Convert sets to arrays for JSON
    for (const key in schema.fields) {
        schema.fields[key] = Array.from(schema.fields[key]).join(' | ');
    }

    // Check for subcollections in the first document
    const firstDoc = snapshot.docs[0];
    schema.subcollections = await getSubcollections(firstDoc.ref, indent + '  ');

    return schema;
}

async function main() {
    console.log('Extracting Firestore schema...');
    const topCollections = await db.listCollections();
    const fullSchema = {};

    for (const col of topCollections) {
        console.log(`Processing collection: ${col.id}`);
        fullSchema[col.id] = await getCollectionSchema(col);
    }

    // Generate Mermaid Diagram
    let mermaid = 'erDiagram\n';
    for (const [colName, colData] of Object.entries(fullSchema)) {
        mermaid += `    ${colName.toUpperCase().replace(/[^A-Z]/g, '_')} {\n`;
        for (const [fieldName, fieldType] of Object.entries(colData.fields)) {
            mermaid += `        ${fieldType.replace(/ | /g, '_')} ${fieldName}\n`;
        }
        mermaid += '    }\n';

        // Add subcollections
        for (const [subColName, subColData] of Object.entries(colData.subcollections)) {
            const subName = `${colName.toUpperCase()}_${subColName.toUpperCase()}`.replace(/[^A-Z]/g, '_');
            mermaid += `    ${subName} {\n`;
            for (const [fieldName, fieldType] of Object.entries(subColData.fields)) {
                mermaid += `        ${fieldType.replace(/ | /g, '_')} ${fieldName}\n`;
            }
            mermaid += '    }\n';
            mermaid += `    ${colName.toUpperCase().replace(/[^A-Z]/g, '_')} ||--|{ ${subName} : contains\n`;
        }
    }

    fs.writeFileSync('firestore_schema.json', JSON.stringify(fullSchema, null, 2));
    fs.writeFileSync('firestore_schema.md', '```mermaid\n' + mermaid + '```\n');

    console.log('\nSuccess! Files generated:');
    console.log('- firestore_schema.json (Raw data)');
    console.log('- firestore_schema.md (Mermaid diagram for draw.io)');
    console.log('\nYou can copy the content of firestore_schema.md into draw.io by going to:');
    console.log('Arrange -> Insert -> Advanced -> Mermaid...');
}

main().catch(console.error);
