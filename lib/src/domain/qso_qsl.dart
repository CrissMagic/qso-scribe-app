enum QslOutgoing { unmarked, pending, sent }

enum QslIncoming { unmarked, pending, received }

typedef QslTracking = ({QslOutgoing outgoing, QslIncoming incoming});

const emptyQslTracking = (
  outgoing: QslOutgoing.unmarked,
  incoming: QslIncoming.unmarked,
);
