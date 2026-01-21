document.addEventListener('DOMContentLoaded', function() {
    // Mobile sidebar toggle
    const toggleSidebar = () => {
        const sidebar = document.querySelector('.sidebar');
        sidebar.classList.toggle('active');
    };

    // Add mobile menu button if on mobile
    if (window.innerWidth <= 767) {
        const topBar = document.querySelector('.top-bar');
        if (topBar) {
            const menuBtn = document.createElement('div');
            menuBtn.className = 'menu-btn';
            menuBtn.innerHTML = '<i class="fas fa-bars"></i>';
            menuBtn.addEventListener('click', toggleSidebar);
            topBar.prepend(menuBtn);
            
            // Add styles for menu button
            const style = document.createElement('style');
            style.textContent = `
                .menu-btn {
                    font-size: 24px;
                    cursor: pointer;
                    color: var(--primary);
                }
            `;
            document.head.appendChild(style);
        }
    }

    // Simulation of data for charts
    // In a real application, this would be fetched from an API
    simulateCharts();

    // Implement logout functionality
    setupLogoutButton();
});

function simulateCharts() {
    // This is a placeholder function
    // In a real application, you would use a charting library like Chart.js
    
    // Get chart containers
    const userActivityChart = document.querySelector('.chart-card.wide .placeholder-chart');
    const serviceCategoriesChart = document.querySelector('.chart-card:nth-of-type(2) .placeholder-pie-chart');
    const userLocationsChart = document.querySelector('.chart-card:nth-of-type(3) .placeholder-pie-chart');
    
    // Add shimmer effect to indicate loading
    [userActivityChart, serviceCategoriesChart, userLocationsChart].forEach(chart => {
        if (chart) {
            chart.innerHTML = '<div class="loading-text">Loading chart data...</div>';
        }
    });
    
    // Styles for loading text
    const style = document.createElement('style');
    style.textContent = `
        .loading-text {
            color: var(--text-light);
            font-size: 14px;
            text-align: center;
            animation: pulse 1.5s infinite;
        }
        
        @keyframes pulse {
            0% { opacity: 0.3; }
            50% { opacity: 1; }
            100% { opacity: 0.3; }
        }
    `;
    document.head.appendChild(style);
    
    // Simulate data loading delay
    setTimeout(() => {
        // In a real application, you would initialize charts here
        console.log('Charts would be initialized here with real data');
    }, 1500);
}

// Notification functionality
document.addEventListener('click', function(event) {
    if (event.target.closest('.notifications')) {
        // Toggle notifications panel
        alert('Notifications panel would open here');
    }
});

// User profile dropdown
document.addEventListener('click', function(event) {
    if (event.target.closest('.profile')) {
        // Toggle profile dropdown
        const dropdown = document.createElement('div');
        dropdown.className = 'profile-dropdown';
        dropdown.innerHTML = `
            <ul>
                <li><a href="#"><i class="fas fa-user"></i> My Profile</a></li>
                <li><a href="#"><i class="fas fa-cog"></i> Settings</a></li>
                <li><a href="#" class="logout-btn"><i class="fas fa-sign-out-alt"></i> Logout</a></li>
            </ul>
        `;
        
        // Remove existing dropdown if any
        const existing = document.querySelector('.profile-dropdown');
        if (existing) {
            existing.remove();
            return;
        }
        
        // Add styles for dropdown
        const style = document.createElement('style');
        style.textContent = `
            .profile-dropdown {
                position: absolute;
                top: 70px;
                right: 30px;
                background: var(--white);
                border-radius: 8px;
                box-shadow: 0 5px 15px rgba(0,0,0,0.1);
                z-index: 100;
                min-width: 180px;
                overflow: hidden;
            }
            
            .profile-dropdown ul {
                list-style: none;
            }
            
            .profile-dropdown li {
                border-bottom: 1px solid var(--border);
            }
            
            .profile-dropdown li:last-child {
                border-bottom: none;
            }
            
            .profile-dropdown a {
                display: flex;
                align-items: center;
                padding: 12px 15px;
                color: var(--text);
                text-decoration: none;
                transition: background 0.3s;
            }
            
            .profile-dropdown a:hover {
                background: #f5f5f5;
            }
            
            .profile-dropdown i {
                margin-right: 10px;
                width: 20px;
                text-align: center;
            }
        `;
        document.head.appendChild(style);
        
        const userProfile = document.querySelector('.user-profile');
        if (userProfile) {
            userProfile.appendChild(dropdown);
            
            // Setup logout button
            setupLogoutButton();
            
            // Close dropdown when clicking outside
            const closeDropdown = function(e) {
                if (!e.target.closest('.profile-dropdown') && !e.target.closest('.profile')) {
                    dropdown.remove();
                    document.removeEventListener('click', closeDropdown);
                }
            };
            
            // Use setTimeout to prevent immediate closing
            setTimeout(() => {
                document.addEventListener('click', closeDropdown);
            }, 100);
        }
    }
});

// Setup logout button
function setupLogoutButton() {
    const logoutBtn = document.querySelector('.logout-btn');
    if (logoutBtn) {
        logoutBtn.addEventListener('click', function(e) {
            e.preventDefault();
            // In a real application, this would perform logout operations
            // For demo purposes, just redirect to index page
            window.location.href = 'index.html?logout=success';
        });
    }
} 