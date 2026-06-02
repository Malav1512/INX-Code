import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getReports from '@salesforce/apex/ReportsController.getReports';

export default class ReportsManagement extends NavigationMixin(LightningElement) {
    @track selectedCategory = 'recent';
    @track searchKey = '';
    @track reportsList = [];
    @track selectedFolder = null;
    error;

    @wire(getReports)
    wiredReports({ error, data }) {
        if (data) {
            this.reportsList = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            console.error('Error loading reports:', error);
        }
    }

    // Getters for Dynamic Sidebar Selection Classes
    get recentClass() {
        return this.selectedCategory === 'recent' ? 'nav-item active' : 'nav-item';
    }

    get createdByMeClass() {
        return this.selectedCategory === 'created_by_me' ? 'nav-item active' : 'nav-item';
    }

    get privateReportsClass() {
        return this.selectedCategory === 'private_reports' ? 'nav-item active' : 'nav-item';
    }

    get allReportsClass() {
        return this.selectedCategory === 'all_reports' ? 'nav-item active' : 'nav-item';
    }

    get allFoldersClass() {
        return this.selectedCategory === 'all_folders' ? 'nav-item active' : 'nav-item';
    }

    get foldersCreatedByMeClass() {
        return this.selectedCategory === 'folders_created_by_me' ? 'nav-item active' : 'nav-item';
    }

    get sharedFoldersClass() {
        return this.selectedCategory === 'shared_folders' ? 'nav-item active' : 'nav-item';
    }

    get allFavoritesClass() {
        return this.selectedCategory === 'all_favorites' ? 'nav-item active' : 'nav-item';
    }

    // Getters for Dynamic Titles
    get pageTitle() {
        if (this.selectedFolder) {
            return this.selectedFolder;
        }
        switch (this.selectedCategory) {
            case 'recent': return 'Recent Reports';
            case 'created_by_me': return 'Reports Created by Me';
            case 'private_reports': return 'Private Reports';
            case 'all_reports': return 'All Reports';
            case 'all_folders': return 'Folders';
            case 'folders_created_by_me': return 'Folders Created by Me';
            case 'shared_folders': return 'Folders Shared with Me';
            case 'all_favorites': return 'Favorite Reports';
            default: return 'Reports';
        }
    }

    get nameColumnHeader() {
        return (this.selectedCategory.includes('folder') && !this.selectedFolder) ? 'Folder Name' : 'Report Name';
    }

    get searchPlaceholder() {
        if (this.selectedCategory.includes('folder') && !this.selectedFolder) {
            return 'Search folders...';
        }
        return 'Search reports...';
    }

    get pageSubtitle() {
        const count = this.filteredItems.length;
        return count === 1 ? '1 item' : `${count} items`;
    }

    get parentFolderCategoryName() {
        switch (this.selectedCategory) {
            case 'folders_created_by_me': return 'Folders Created by Me';
            case 'shared_folders': return 'Folders Shared with Me';
            default: return 'Folders';
        }
    }

    // Compute active items based on active sidebar tab and search query
    get filteredItems() {
        let items = [];

        // 1. Sidebar Tab/Selected Folder filter
        if (this.selectedFolder) {
            // Show reports inside the selected folder
            items = this.reportsList.filter(r => r.folder === this.selectedFolder);
        } else if (this.selectedCategory.includes('folder')) {
            // Compute folder names dynamically from the loaded reports data
            const folderNames = new Set(this.reportsList.map(r => r.folder));
            items = Array.from(folderNames).map((fName, idx) => {
                const count = this.reportsList.filter(r => r.folder === fName).length;
                return {
                    id: `folder-${idx}`,
                    name: fName,
                    description: `Contains ${count} partner portal analytical reports.`,
                    folder: '-',
                    createdBy: 'System Administrator',
                    createdOn: 'N/A',
                    isFolder: true
                };
            });

            // Specific folder filters
            if (this.selectedCategory === 'folders_created_by_me') {
                items = items.filter(f => f.name.toLowerCase().includes('private') || f.name.toLowerCase().includes('partner'));
            } else if (this.selectedCategory === 'shared_folders') {
                items = items.filter(f => !f.name.toLowerCase().includes('private'));
            }
        } else {
            // Report filters
            if (this.selectedCategory === 'recent') {
                items = this.reportsList.filter(r => r.isRecent);
            } else if (this.selectedCategory === 'created_by_me') {
                items = this.reportsList.filter(r => r.isCreatedByMe);
            } else if (this.selectedCategory === 'private_reports') {
                items = this.reportsList.filter(r => r.isPrivate);
            } else if (this.selectedCategory === 'all_favorites') {
                items = this.reportsList.filter(r => r.isFavorite);
            } else {
                items = [...this.reportsList];
            }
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
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Report_View__c'
            },
            state: {
                c__reportId: id,
                c__reportName: reportName
            }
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
