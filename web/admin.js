// Admin Portal Common Functionality

// Global variables
let notifications = [];
let searchResults = {
    homeowners: [],
    serviceProviders: [],
    bookings: [],
    logs: []
};

// Initialize admin functionality
document.addEventListener('DOMContentLoaded', function() {
    setupSearch();
    setupNotifications();
    setupProfileDropdown();
    ensureConsistentAdminIcon();
});

// Ensure consistent admin icon across all pages
function ensureConsistentAdminIcon() {
    const profileElement = document.querySelector('.profile');
    if (!profileElement) return;
    
    // Check if the profile has the correct structure
    const avatarElement = profileElement.querySelector('.default-avatar');
    
    // If there's an image instead of the default avatar, replace it
    const imgElement = profileElement.querySelector('img');
    if (imgElement) {
        // Create the default avatar element
        const defaultAvatar = document.createElement('div');
        defaultAvatar.className = 'default-avatar';
        
        // Create the icon
        const icon = document.createElement('i');
        icon.className = 'fas fa-user-shield';
        
        // Append icon to avatar
        defaultAvatar.appendChild(icon);
        
        // Replace the image with the default avatar
        profileElement.replaceChild(defaultAvatar, imgElement);
    }
    
    // If there's a default avatar but with the wrong icon, fix it
    if (avatarElement) {
        const iconElement = avatarElement.querySelector('i');
        if (iconElement && !iconElement.classList.contains('fa-user-shield')) {
            iconElement.className = 'fas fa-user-shield';
        }
    }
}

// Setup search functionality
function setupSearch() {
    const searchInput = document.querySelector('.top-bar .search-box input');
    if (!searchInput) return;
    
    // Create search results dropdown
    const searchResultsContainer = document.createElement('div');
    searchResultsContainer.className = 'search-results';
    searchResultsContainer.style.display = 'none';
    document.querySelector('.search-box').appendChild(searchResultsContainer);
    
    // Add event listeners
    searchInput.addEventListener('input', debounce(function() {
        const query = this.value.trim();
        if (query.length >= 2) {
            performSearch(query, searchResultsContainer);
        } else {
            searchResultsContainer.style.display = 'none';
        }
    }, 300));
    
    // Close search results when clicking outside
    document.addEventListener('click', function(event) {
        if (!event.target.closest('.search-box')) {
            searchResultsContainer.style.display = 'none';
        }
    });
}

// Perform global search across collections
async function performSearch(query, resultsContainer) {
    try {
        resultsContainer.innerHTML = '<div class="search-loading">Searching...</div>';
        resultsContainer.style.display = 'block';
        
        // Get current page to highlight relevant results
        const currentPage = getCurrentPage();
        
        // Perform searches in parallel
        const [homeowners, serviceProviders, bookings, logs] = await Promise.all([
            searchHomeowners(query),
            searchServiceProviders(query),
            searchBookings(query),
            searchLogs(query)
        ]);
        
        // Store results for potential use elsewhere
        searchResults = {
            homeowners,
            serviceProviders,
            bookings,
            logs
        };
        
        // Build results HTML
        let resultsHTML = '';
        
        // Add section for homeowners if results exist
        if (homeowners.length > 0) {
            resultsHTML += buildResultsSection('Homeowners', homeowners, 'users.html', currentPage === 'users');
        }
        
        // Add section for service providers if results exist
        if (serviceProviders.length > 0) {
            resultsHTML += buildResultsSection('Service Providers', serviceProviders, 'service_providers.html', currentPage === 'service_providers');
        }
        
        // Add section for bookings if results exist
        if (bookings.length > 0) {
            resultsHTML += buildResultsSection('Bookings', bookings, 'dashboard.html', currentPage === 'dashboard');
        }
        
        // Add section for logs if results exist
        if (logs.length > 0) {
            resultsHTML += buildResultsSection('System Logs', logs, 'logs.html', currentPage === 'logs');
        }
        
        // Display results or no results message
        if (resultsHTML) {
            resultsContainer.innerHTML = resultsHTML;
        } else {
            resultsContainer.innerHTML = '<div class="no-results">No results found</div>';
        }
    } catch (error) {
        console.error('Search error:', error);
        resultsContainer.innerHTML = '<div class="search-error">Error performing search</div>';
    }
}

// Build HTML for a section of search results
function buildResultsSection(title, items, linkUrl, isCurrentPage) {
    let html = `
        <div class="search-section ${isCurrentPage ? 'current' : ''}">
            <h3>${title} <span class="result-count">(${items.length})</span></h3>
            <ul>
    `;
    
    // Add up to 5 items from each section
    items.slice(0, 5).forEach(item => {
        html += `
            <li>
                <a href="${linkUrl}${item.id ? '?id=' + item.id : ''}">
                    <div class="result-icon">
                        <i class="fas ${getIconForType(title)}"></i>
                    </div>
                    <div class="result-details">
                        <span class="result-title">${item.displayName || item.fullName || item.event || 'No name'}</span>
                        <span class="result-subtitle">${item.email || item.category || item.status || ''}</span>
                    </div>
                </a>
            </li>
        `;
    });
    
    // Add "View all" link if there are more results
    if (items.length > 5) {
        html += `
            <li class="view-all-results">
                <a href="${linkUrl}?search=${encodeURIComponent(document.querySelector('.search-box input').value)}">
                    View all ${items.length} results
                </a>
            </li>
        `;
    }
    
    html += `
            </ul>
        </div>
    `;
    
    return html;
}

// Get appropriate icon for result type
function getIconForType(type) {
    switch (type) {
        case 'Homeowners': return 'fa-user';
        case 'Service Providers': return 'fa-toolbox';
        case 'Bookings': return 'fa-calendar-check';
        case 'System Logs': return 'fa-clipboard-list';
        default: return 'fa-file';
    }
}

// Get current page name from URL
function getCurrentPage() {
    const path = window.location.pathname;
    if (path.includes('dashboard')) return 'dashboard';
    if (path.includes('users')) return 'users';
    if (path.includes('service_providers')) return 'service_providers';
    if (path.includes('logs')) return 'logs';
    if (path.includes('analytics')) return 'analytics';
    if (path.includes('settings')) return 'settings';
    return '';
}

// Search functions for different collections
async function searchHomeowners(query) {
    try {
        query = query.toLowerCase();
        const snapshot = await db.collection('homeowners').get();
        return snapshot.docs
            .map(doc => ({
                id: doc.id,
                ...doc.data(),
                displayName: getHomeownerDisplayName(doc.data())
            }))
            .filter(homeowner => {
                const firstName = (homeowner.firstName || homeowner.firstname || '').toLowerCase();
                const lastName = (homeowner.lastName || homeowner.lastname || '').toLowerCase();
                const email = (homeowner.email || '').toLowerCase();
                const phone = (homeowner.mobileNumber || homeowner.phoneNumber || homeowner.phone || '').toLowerCase();
                
                return firstName.includes(query) || 
                       lastName.includes(query) || 
                       email.includes(query) || 
                       phone.includes(query);
            });
    } catch (error) {
        console.error('Error searching homeowners:', error);
        return [];
    }
}

// Helper function to get homeowner display name
function getHomeownerDisplayName(data) {
    const firstName = data.firstName || data.firstname || '';
    const lastName = data.lastName || data.lastname || '';
    return (firstName || lastName) ? `${firstName} ${lastName}`.trim() : 'No Name';
}

async function searchServiceProviders(query) {
    try {
        query = query.toLowerCase();
        const snapshot = await db.collection('service_providers').get();
        return snapshot.docs
            .map(doc => {
                const data = doc.data();
                // Get the correct name
                let fullName = 'No Name';
                if (data.personalInfo && data.personalInfo.fullName) {
                    fullName = data.personalInfo.fullName;
                } else if (data.fullName) {
                    fullName = data.fullName;
                }
                
                // Get service type
                let serviceType = 'Not specified';
                if (data.serviceType) {
                    serviceType = data.serviceType;
                } else if (data.serviceInfo && data.serviceInfo.serviceType) {
                    serviceType = data.serviceInfo.serviceType;
                }
                
                return {
                    id: doc.id,
                    ...data,
                    fullName,
                    serviceType
                };
            })
            .filter(provider => {
                const fullName = (provider.fullName || '').toLowerCase();
                const serviceType = (provider.serviceType || '').toLowerCase();
                const email = (provider.email || '').toLowerCase();
                const phone = (provider.phone || provider.phoneNumber || '').toLowerCase();
                
                return fullName.includes(query) || 
                       serviceType.includes(query) || 
                       email.includes(query) || 
                       phone.includes(query);
            });
    } catch (error) {
        console.error('Error searching service providers:', error);
        return [];
    }
}

async function searchBookings(query) {
    try {
        query = query.toLowerCase();
        const snapshot = await db.collection('bookings').get();
        return snapshot.docs
            .map(doc => ({
                id: doc.id,
                ...doc.data()
            }))
            .filter(booking => {
                const customerName = (booking.customerName || '').toLowerCase();
                const serviceType = (booking.jobType || booking.provider?.serviceType || '').toLowerCase();
                const status = (booking.status || '').toLowerCase();
                
                return customerName.includes(query) || 
                       serviceType.includes(query) || 
                       status.includes(query) || 
                       doc.id.toLowerCase().includes(query);
            });
    } catch (error) {
        console.error('Error searching bookings:', error);
        return [];
    }
}

async function searchLogs(query) {
    try {
        query = query.toLowerCase();
        const snapshot = await db.collection('logs')
            .orderBy('timestamp', 'desc')
            .limit(100)
            .get();
            
        return snapshot.docs
            .map(doc => {
                const data = doc.data();
                
                // Format the timestamp
                let formattedTimestamp = 'Unknown time';
                if (data.timestamp) {
                    const timestamp = data.timestamp.toDate();
                    formattedTimestamp = timestamp.toLocaleString();
                }
                
                return {
                    id: doc.id,
                    ...data,
                    formattedTimestamp,
                    event: data.event || 'Unknown event',
                    category: data.category || 'System'
                };
            })
            .filter(log => {
                const event = (log.event || '').toLowerCase();
                const category = (log.category || '').toLowerCase();
                const source = (log.source || '').toLowerCase();
                const userId = (log.userId || '').toLowerCase();
                
                return event.includes(query) || 
                       category.includes(query) || 
                       source.includes(query) || 
                       userId.includes(query);
            });
    } catch (error) {
        console.error('Error searching logs:', error);
        return [];
    }
}

// Setup notifications functionality
function setupNotifications() {
    const notificationsIcon = document.querySelector('.notifications');
    if (!notificationsIcon) return;
    
    // Create notifications dropdown
    const notificationsDropdown = document.createElement('div');
    notificationsDropdown.className = 'notifications-dropdown';
    notificationsDropdown.style.display = 'none';
    notificationsIcon.appendChild(notificationsDropdown);
    
    // Add event listener to toggle dropdown
    notificationsIcon.addEventListener('click', function(event) {
        event.stopPropagation();
        const isVisible = notificationsDropdown.style.display === 'block';
        
        if (isVisible) {
            notificationsDropdown.style.display = 'none';
        } else {
            // Update notifications before showing
            updateNotifications(notificationsDropdown);
            notificationsDropdown.style.display = 'block';
        }
    });
    
    // Close dropdown when clicking outside
    document.addEventListener('click', function() {
        notificationsDropdown.style.display = 'none';
    });
    
    // Initial fetch of notifications
    fetchNotifications();
    
    // Set up periodic refresh of notifications (every 5 minutes)
    setInterval(fetchNotifications, 5 * 60 * 1000);
}

// Fetch notifications from Firestore
async function fetchNotifications() {
    try {
        // Get recent logs that might be important for notifications
        const snapshot = await db.collection('logs')
            .where('level', 'in', ['ERROR', 'WARNING', 'SUCCESS'])
            .orderBy('timestamp', 'desc')
            .limit(10)
            .get();
            
        const newNotifications = [];
        
        snapshot.forEach(doc => {
            const data = doc.data();
            
            // Format the timestamp
            let timestamp = new Date();
            if (data.timestamp) {
                timestamp = data.timestamp.toDate();
            }
            
            // Create notification object
            newNotifications.push({
                id: doc.id,
                title: data.event || 'System Notification',
                message: getNotificationMessage(data),
                timestamp: timestamp,
                type: data.level.toLowerCase(),
                read: false,
                link: getNotificationLink(data)
            });
        });
        
        // Add some system notifications
        const now = new Date();
        
        // New user notification
        newNotifications.push({
            id: 'system-new-users',
            title: 'New Users',
            message: '5 new users registered this week',
            timestamp: new Date(now.getTime() - 2 * 60 * 60 * 1000), // 2 hours ago
            type: 'info',
            read: false,
            link: 'users.html'
        });
        
        // System update notification
        newNotifications.push({
            id: 'system-update',
            title: 'System Update',
            message: 'New features available in the admin portal',
            timestamp: new Date(now.getTime() - 12 * 60 * 60 * 1000), // 12 hours ago
            type: 'success',
            read: false,
            link: 'settings.html'
        });
        
        // Update global notifications array
        notifications = newNotifications.sort((a, b) => b.timestamp - a.timestamp);
        
        // Update badge count
        updateNotificationBadge();
    } catch (error) {
        console.error('Error fetching notifications:', error);
    }
}

// Get appropriate message for notification based on log data
function getNotificationMessage(logData) {
    if (logData.category === 'Authentication') {
        return `Authentication ${logData.level.toLowerCase()}: ${logData.event}`;
    } else if (logData.category === 'User') {
        return `User activity: ${logData.event}`;
    } else {
        return logData.event || 'System notification';
    }
}

// Get appropriate link for notification based on log data
function getNotificationLink(logData) {
    if (logData.category === 'Authentication') {
        return 'logs.html?category=Authentication';
    } else if (logData.category === 'User') {
        return 'users.html';
    } else if (logData.source === 'Service Provider') {
        return 'service_providers.html';
    } else {
        return 'logs.html';
    }
}

// Update notifications dropdown content
function updateNotifications(dropdown) {
    let html = '<h3>Notifications</h3>';
    
    if (notifications.length === 0) {
        html += '<div class="no-notifications">No notifications</div>';
    } else {
        html += '<ul>';
        
        notifications.forEach(notification => {
            const timeAgo = formatTimeAgo(notification.timestamp);
            
            html += `
                <li class="${notification.read ? 'read' : 'unread'} ${notification.type}">
                    <a href="${notification.link}" data-id="${notification.id}">
                        <div class="notification-icon">
                            <i class="fas ${getNotificationIcon(notification.type)}"></i>
                        </div>
                        <div class="notification-content">
                            <div class="notification-title">${notification.title}</div>
                            <div class="notification-message">${notification.message}</div>
                            <div class="notification-time">${timeAgo}</div>
                        </div>
                    </a>
                </li>
            `;
        });
        
        html += '</ul>';
        html += '<div class="notifications-footer"><a href="logs.html">View All</a></div>';
    }
    
    dropdown.innerHTML = html;
    
    // Add event listeners for marking as read
    dropdown.querySelectorAll('li a').forEach(link => {
        link.addEventListener('click', function(event) {
            const id = this.getAttribute('data-id');
            markNotificationAsRead(id);
        });
    });
}

// Update notification badge count
function updateNotificationBadge() {
    const badge = document.querySelector('.notifications .badge');
    if (!badge) return;
    
    const unreadCount = notifications.filter(n => !n.read).length;
    badge.textContent = unreadCount;
    
    // Hide badge if no unread notifications
    if (unreadCount === 0) {
        badge.style.display = 'none';
    } else {
        badge.style.display = 'flex';
    }
}

// Mark notification as read
function markNotificationAsRead(id) {
    const notification = notifications.find(n => n.id === id);
    if (notification) {
        notification.read = true;
        updateNotificationBadge();
    }
}

// Get appropriate icon for notification type
function getNotificationIcon(type) {
    switch (type) {
        case 'error': return 'fa-exclamation-circle';
        case 'warning': return 'fa-exclamation-triangle';
        case 'success': return 'fa-check-circle';
        case 'info': 
        default: return 'fa-info-circle';
    }
}

// Format time ago string
function formatTimeAgo(date) {
    const now = new Date();
    const diffMs = now - date;
    const diffSecs = Math.floor(diffMs / 1000);
    const diffMins = Math.floor(diffSecs / 60);
    const diffHours = Math.floor(diffMins / 60);
    const diffDays = Math.floor(diffHours / 24);
    
    if (diffSecs < 60) {
        return 'Just now';
    } else if (diffMins < 60) {
        return `${diffMins}m ago`;
    } else if (diffHours < 24) {
        return `${diffHours}h ago`;
    } else if (diffDays < 7) {
        return `${diffDays}d ago`;
    } else {
        return date.toLocaleDateString();
    }
}

// Setup profile dropdown
function setupProfileDropdown() {
    const profileElement = document.querySelector('.profile');
    if (!profileElement) return;
    
    // Create profile dropdown
    const profileDropdown = document.createElement('div');
    profileDropdown.className = 'profile-dropdown';
    profileDropdown.style.display = 'none';
    profileElement.appendChild(profileDropdown);
    
    // Add dropdown content
    profileDropdown.innerHTML = `
        <ul>
            <li><a href="settings.html"><i class="fas fa-user"></i> My Profile</a></li>
            <li><a href="settings.html?tab=security"><i class="fas fa-lock"></i> Security</a></li>
            <li><a href="settings.html?tab=notifications"><i class="fas fa-bell"></i> Notification Settings</a></li>
            <li class="divider"></li>
            <li><a href="#" id="logoutBtn"><i class="fas fa-sign-out-alt"></i> Logout</a></li>
        </ul>
    `;
    
    // Add event listener to toggle dropdown
    profileElement.addEventListener('click', function(event) {
        event.stopPropagation();
        const isVisible = profileDropdown.style.display === 'block';
        
        if (isVisible) {
            profileDropdown.style.display = 'none';
        } else {
            profileDropdown.style.display = 'block';
        }
    });
    
    // Close dropdown when clicking outside
    document.addEventListener('click', function() {
        profileDropdown.style.display = 'none';
    });
    
    // Add logout functionality
    document.getElementById('logoutBtn')?.addEventListener('click', function(event) {
        event.preventDefault();
        logout();
    });
    
    // Add event listener for sidebar logout button
    document.querySelector('.sidebar-logout-btn')?.addEventListener('click', function(event) {
        event.preventDefault();
        logout();
    });
}

// Logout function
async function logout() {
    try {
        // Show loading indicator
        const loadingModal = document.createElement('div');
        loadingModal.className = 'loading-modal';
        loadingModal.innerHTML = `
            <div class="loading-content">
                <div class="spinner"></div>
                <p>Logging out...</p>
            </div>
        `;
        document.body.appendChild(loadingModal);
        
        // Log the logout action
        try {
            await logActivity('admin', 'Admin logged out', 'INFO', 'Authentication', 'Admin Portal');
        } catch (e) {
            console.warn('Could not log logout activity:', e);
        }
        
        // Sign out from Firebase
        await firebase.auth().signOut();
        
        // Redirect to index page
        window.location.href = 'index.html?logout=success';
    } catch (error) {
        console.error('Error during logout:', error);
        alert('Error during logout. Please try again.');
        
        // Remove loading modal on error
        document.querySelector('.loading-modal')?.remove();
    }
}

// Utility function to log admin activities
async function logActivity(userId, event, level = 'INFO', category = 'System', source = 'Admin Portal', additionalDetails = {}) {
    try {
        // Get admin user info if available
        let adminInfo = {};
        try {
            const currentUser = firebase.auth().currentUser;
            if (currentUser) {
                adminInfo = {
                    email: currentUser.email,
                    displayName: currentUser.displayName || 'Admin User',
                    uid: currentUser.uid
                };
            }
        } catch (e) {
            console.warn('Could not get current user:', e);
        }
        
        // Create log entry
        const logEntry = {
            userId: userId || (adminInfo.uid || 'admin'),
            event: event,
            level: level,
            category: category,
            source: source,
            ipAddress: 'Admin Console',
            userAgent: navigator.userAgent,
            timestamp: firebase.firestore.FieldValue.serverTimestamp(),
            details: {
                ...additionalDetails,
                adminInfo: adminInfo,
                page: window.location.pathname
            }
        };
        
        // Add user display info if available
        if (adminInfo.displayName) {
            logEntry.userDisplayInfo = adminInfo.displayName;
        } else if (adminInfo.email) {
            logEntry.userDisplayInfo = adminInfo.email;
        }
        
        // Store in Firestore
        await db.collection('logs').add(logEntry);
        return true;
    } catch (error) {
        console.error('Error logging activity:', error);
        return false;
    }
}

// Utility function to debounce function calls
function debounce(func, wait) {
    let timeout;
    return function() {
        const context = this;
        const args = arguments;
        clearTimeout(timeout);
        timeout = setTimeout(() => {
            func.apply(context, args);
        }, wait);
    };
} 