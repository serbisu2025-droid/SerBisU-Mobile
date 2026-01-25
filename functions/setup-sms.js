#!/usr/bin/env node

/**
 * SMS Setup Script for SerBisU Admin Portal
 * Run this script to configure your Semaphore API key
 */

const { execSync } = require('child_process');
const readline = require('readline');

const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout
});

console.log('🔐 SerBisu SMS Setup Script');
console.log('========================\n');

async function askQuestion(question) {
  return new Promise((resolve) => {
    rl.question(question, resolve);
  });
}

async function setupSMS() {
  try {
    console.log('This script will help you configure your Semaphore SMS API key securely.\n');
    
    // Check if Firebase CLI is installed
    try {
      execSync('firebase --version', { stdio: 'ignore' });
      console.log('✅ Firebase CLI is installed');
    } catch (error) {
      console.log('❌ Firebase CLI is not installed');
      console.log('Please install Firebase CLI first: npm install -g firebase-tools');
      console.log('Then run: firebase login');
      process.exit(1);
    }
    
    // Check if user is logged in to Firebase
    try {
      execSync('firebase projects:list', { stdio: 'ignore' });
      console.log('✅ Firebase CLI is authenticated');
    } catch (error) {
      console.log('❌ Firebase CLI is not authenticated');
      console.log('Please run: firebase login');
      process.exit(1);
    }
    
    // Get Semaphore API key
    const apiKey = await askQuestion('Enter your Semaphore API key: ');
    
    if (!apiKey || apiKey.trim() === '') {
      console.log('❌ API key cannot be empty');
      process.exit(1);
    }
    
    // Get sender name
    const senderName = await askQuestion('Enter sender name (default: SerBisU): ') || 'SerBisU';
    
    console.log('\n🔧 Configuring Firebase Functions...');
    
    // Set Firebase Functions config
    try {
      execSync(`firebase functions:config:set semaphore.api_key="${apiKey}"`, { stdio: 'inherit' });
      execSync(`firebase functions:config:set semaphore.sender_name="${senderName}"`, { stdio: 'inherit' });
      console.log('✅ Firebase Functions config updated');
    } catch (error) {
      console.log('❌ Failed to update Firebase Functions config');
      console.log('Error:', error.message);
      process.exit(1);
    }
    
    console.log('\n📦 Installing dependencies...');
    
    // Install dependencies
    try {
      execSync('npm install', { stdio: 'inherit' });
      console.log('✅ Dependencies installed');
    } catch (error) {
      console.log('❌ Failed to install dependencies');
      console.log('Error:', error.message);
      process.exit(1);
    }
    
    console.log('\n🚀 Deploying Firebase Functions...');
    
    // Deploy functions
    try {
      execSync('firebase deploy --only functions', { stdio: 'inherit' });
      console.log('✅ Firebase Functions deployed successfully');
    } catch (error) {
      console.log('❌ Failed to deploy Firebase Functions');
      console.log('Error:', error.message);
      process.exit(1);
    }
    
    console.log('\n🎉 SMS setup completed successfully!');
    console.log('\n📋 Next steps:');
    console.log('1. Open your SerBisU admin portal');
    console.log('2. Go to Settings > SMS Announcements');
    console.log('3. Test sending an SMS announcement');
    console.log('\n📚 For more information, see README-SMS-SETUP.md');
    
  } catch (error) {
    console.error('❌ Setup failed:', error.message);
    process.exit(1);
  } finally {
    rl.close();
  }
}

// Run setup
setupSMS();
