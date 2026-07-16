import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getReports from '@salesforce/apex/ReportsController.getReports';
import getPartnerAccountId from '@salesforce/apex/ReportsController.getPartnerAccountId';
import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';

export default class ReportsManagement extends NavigationMixin(LightningElement) {
    @track selectedCategory = '';
    @track searchKey = '';
    @track reportsList = [];
    @track rawReports = [];
    @track isEndUser = false;
    @track selectedFolder = null;
    @track partnerAccountId = null;
    error;

    @wire(getPartnerAccountId)
    wiredPartnerAccountId({ error, data }) {
        if (data) {
            this.partnerAccountId = data;
        } else if (error) {
            console.error('Error fetching partner account ID:', error);
        }
    }

    @wire(getEndUserDashboardData)
    wiredEndUserData({ error, data }) {
        if (data) {
            this.isEndUser = data.isEndUser;
            this.updateReportsList();
        } else if (error) {
            console.error('Error loading end user info:', error);
        }
    }

    @wire(getReports)
    wiredReports({ error, data }) {
        if (data) {
            this.rawReports = [...data];
            this.error = undefined;
        } else if (error) {
            this.rawReports = [];
            this.error = error;
            console.error('Error loading reports:', error);
        }
        this.updateReportsList();
    }

    updateReportsList() {
        const customReport = {
            id: 'customer_ticket_report',
            name: 'Tickets by Customer',
            description: 'Detailed report showing tickets by customer with charts and metrics.',
            folder: 'Ticket By Customer',
            createdBy: 'System Admin',
            createdOn: '6/23/2026, 12:00 PM',
            isFolder: false,
            isSubscribed: false
        };

        let baseList = this.rawReports || [];
        if (this.isEndUser) {
            this.reportsList = [...baseList];
        } else {
            const hasCustom = baseList.some(r => r.id === 'customer_ticket_report');
            if (hasCustom) {
                this.reportsList = [...baseList];
            } else {
                this.reportsList = [customReport, ...baseList];
            }
        }

        // Set the first folder as selected if current category is not in the list of folders
        const FOLDER_ORDER = ['cases', 'Licenses', 'Ticket By Customer'];
        const folders = Array.from(new Set(this.reportsList.map(r => r.folder))).sort((a, b) => {
            const indexA = FOLDER_ORDER.indexOf(a);
            const indexB = FOLDER_ORDER.indexOf(b);
            if (indexA !== -1 && indexB !== -1) {
                return indexA - indexB;
            }
            if (indexA !== -1) return -1;
            if (indexB !== -1) return 1;
            return a.localeCompare(b);
        });

        if (folders.length > 0) {
            if (!this.selectedCategory || !folders.includes(this.selectedCategory)) {
                this.selectedCategory = folders[0];
            }
        }
    }

    get sidebarFolders() {
        const uniqueFolders = new Set();
        if (this.reportsList) {
            this.reportsList.forEach(r => {
                if (r.folder) {
                    uniqueFolders.add(r.folder);
                }
            });
        }
        const FOLDER_ORDER = ['cases', 'Licenses', 'Ticket By Customer'];
        return Array.from(uniqueFolders).sort((a, b) => {
            const indexA = FOLDER_ORDER.indexOf(a);
            const indexB = FOLDER_ORDER.indexOf(b);
            if (indexA !== -1 && indexB !== -1) {
                return indexA - indexB;
            }
            if (indexA !== -1) return -1;
            if (indexB !== -1) return 1;
            return a.localeCompare(b);
        }).map(folderName => {
            return {
                name: folderName,
                className: this.selectedCategory === folderName ? 'nav-item active' : 'nav-item'
            };
        });
    }

    // Getters for Dynamic Titles
    get pageTitle() {
        return this.selectedCategory ? `${this.selectedCategory} Reports` : 'Reports';
    }

    get nameColumnHeader() {
        return 'Report Name';
    }

    get searchPlaceholder() {
        return 'Search reports...';
    }

    get pageSubtitle() {
        const count = this.filteredItems.length;
        return count === 1 ? '1 item' : `${count} items`;
    }

    get parentFolderCategoryName() {
        return 'Folders';
    }

    // Compute active items based on active sidebar tab and search query
    get filteredItems() {
        let items = [];

        // 1. Sidebar Tab filter (Filter by folder name)
        if (this.selectedCategory) {
            items = this.reportsList.filter(r => r.folder === this.selectedCategory);
        } else {
            items = [...this.reportsList];
        }

        // 2. Search key filter
        if (this.searchKey) {
            const key = this.searchKey.toLowerCase();
            items = items.filter(item => 
                (item.name && item.name.toLowerCase().includes(key)) ||
                (item.description && item.description.toLowerCase().includes(key)) ||
                (item.createdBy && item.createdBy.toLowerCase().includes(key))
            );
        }

        return items.map(item => ({
            ...item,
            iconName: item.isFolder ? 'doctype:folder' : 'doctype:excel_x',
            rowClass: item.isFolder ? 'folder-row' : 'report-row',
            itemType: item.isFolder ? 'folder' : 'report'
        }));
    }

    get hasItems() {
        return this.filteredItems.length > 0;
    }

    // Actions
    handleCategorySelect(event) {
        event.preventDefault();
        event.stopPropagation();
        const category = event.currentTarget.dataset.category;
        console.log('Category selected:', category);
        this.selectedCategory = category;
        this.selectedFolder = null; // Clear selected folder context when selecting a category
    }

    handleSearchChange(event) {
        this.searchKey = event.target.value;
    }

    handleBackToFolders(event) {
        event.preventDefault();
        this.selectedFolder = null;
    }

    navigateToReport(id, reportName) {
        let navState = {
            c__reportId: id,
            c__reportName: reportName
        };
        if (this.partnerAccountId) {
            navState.fv0 = this.partnerAccountId;
        }

        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Report_View__c'
            },
            state: navState
        });
    }

    handleRowClick(event) {
        const id = event.currentTarget.dataset.id;
        const isFolder = event.currentTarget.dataset.type === 'folder';

        if (isFolder) {
            const folderName = event.currentTarget.dataset.name;
            this.selectedFolder = folderName;
            this.searchKey = ''; // Clear search when drilling down into folder
        } else {
            event.preventDefault();
            const reportName = event.currentTarget.dataset.name;
            this.navigateToReport(id, reportName);
        }
    }

    handleBackToReports(event) {
        event.preventDefault();
    }

    handleToggleSubscription(event) {
        const id = event.target.dataset.id;
        const checked = event.target.checked;
        
        this.rawReports = this.rawReports.map(item => {
            if (item.id === id) {
                return { ...item, isSubscribed: checked };
            }
            return item;
        });

        this.reportsList = this.reportsList.map(item => {
            if (item.id === id) {
                return { ...item, isSubscribed: checked };
            }
            return item;
        });

        const toastEvent = new ShowToastEvent({
            title: checked ? 'Subscribed' : 'Unsubscribed',
            message: `Successfully ${checked ? 'subscribed to' : 'unsubscribed from'} report.`,
            variant: 'success'
        });
        this.dispatchEvent(toastEvent);
    }

    handleActionSelect(event) {
        event.stopPropagation();
        const actionValue = event.detail.value;
        const id = event.currentTarget.dataset.id;
        const name = event.currentTarget.dataset.name;
        const type = event.currentTarget.dataset.type;

        if (actionValue === 'run') {
            this.navigateToReport(id, name);
        } else {
            const variant = actionValue === 'delete' ? 'error' : 'success';
            const toastEvent = new ShowToastEvent({
                title: 'Action Triggered',
                message: `Successfully triggered action "${actionValue.toUpperCase()}" for ${type}: "${name}".`,
                variant: variant
            });
            this.dispatchEvent(toastEvent);
        }
    }
}