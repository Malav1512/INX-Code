import { LightningElement, api, track } from 'lwc';

export default class KbVideos extends LightningElement {
    @api categories = [];
    @api articles = [];
    @api paneTitle;
    @api paneDescription;

    get displayTitle() {
        return this.paneTitle || 'Videos';
    }

    get displayDescription() {
        return this.paneDescription !== undefined ? this.paneDescription : 'A collection of videos ranging from Best Enrollment Practices for Invixium devices to tutorial videos for IXM Devices and IXM WEB. New videos will be added periodically. If you have specific requests, please contact our support team.';
    }

    @track searchTerm = '';
    @track searchKey = '';
    @track expandedSections = {};
    
    @track isVideoModalOpen = false;
    @track currentVideoUrl = '';

    delayTimeout;

    get filteredVideosList() {
        const query = this.searchKey.toLowerCase();

        // Group videos by category lookup Id
        const videosByCategory = {};
        this.articles.forEach(art => {
            const matchesQuery = !query || 
                (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                (art.Search_Keywords__c && art.Search_Keywords__c.toLowerCase().includes(query));

            if (!matchesQuery) return;

            const catId = art.Category__c || 'unassigned';
            if (!videosByCategory[catId]) {
                videosByCategory[catId] = [];
            }

            let formattedDate = '';
            if (art.Release_Date__c) {
                formattedDate = art.Release_Date__c;
            } else if (art.LastModifiedDate) {
                formattedDate = new Date(art.LastModifiedDate).toLocaleDateString('en-US', {
                    year: 'numeric',
                    month: 'short',
                    day: 'numeric'
                });
            }

            videosByCategory[catId].push({
                id: art.Id,
                title: art.Title__c || 'Untitled Video',
                date: formattedDate,
                videoUrl: art.Video_URL__c || art.External_Link__c || '#',
                thumbnail: art.Thumbnail_URL__c || ''
            });
        });

        // Map categories to sections
        const sections = this.categories.map(cat => {
            const videos = videosByCategory[cat.Id] || [];

            if (this.expandedSections[cat.Id] === undefined) {
                this.expandedSections[cat.Id] = true; // default expand
            }

            const isOpen = this.expandedSections[cat.Id];

            return {
                id: cat.Id,
                category: cat.Name,
                videos: videos,
                hasVideos: videos.length > 0,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright'
            };
        });

        // Add unassigned if any
        if (videosByCategory['unassigned']) {
            const videos = videosByCategory['unassigned'];
            if (this.expandedSections['unassigned'] === undefined) {
                this.expandedSections['unassigned'] = true;
            }
            const isOpen = this.expandedSections['unassigned'];
            sections.push({
                id: 'unassigned',
                category: 'General Videos',
                videos: videos,
                hasVideos: true,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright'
            });
        }

        return sections.filter(sec => sec.hasVideos);
    }

    get hasVideos() {
        return this.filteredVideosList.length > 0;
    }

    toggleSection(event) {
        const sectionId = event.currentTarget.dataset.section;
        this.expandedSections = {
            ...this.expandedSections,
            [sectionId]: !this.expandedSections[sectionId]
        };
    }

    handleSearchKeyChange(event) {
        this.searchTerm = event.target.value;
        window.clearTimeout(this.delayTimeout);
        this.delayTimeout = setTimeout(() => {
            this.searchKey = this.searchTerm;
        }, 300);
    }

    handlePlayVideo(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            this.currentVideoUrl = url;
            this.isVideoModalOpen = true;
        }
    }

    closeVideoModal() {
        this.isVideoModalOpen = false;
        this.currentVideoUrl = '';
    }
}
